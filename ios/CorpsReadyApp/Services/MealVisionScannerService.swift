import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Vision)
import Vision
#endif

public enum MealScanMode: String, CaseIterable, Identifiable {
    case platePhoto = "Plate Photo AI"
    case labelOCR = "Label OCR (Offline)"
    case barcode = "Barcode"

    public var id: String { rawValue }
}

public struct ScannedMacroEstimate: Codable {
    public var title: String
    public var calories: Int
    public var proteinGrams: Int
    public var carbsGrams: Int
    public var fatGrams: Int
    public var sodiumMg: Int?
    public var sourceMode: String
    public var confidenceLabel: String
    public var exifStripped: Bool
    public var detectedItems: [String]
}

/// Parses standard FDA / MRE / DFAC Nutrition Facts text completely on-device without network access.
public enum NutritionLabelParser {
    public static func parse(ocrText: String) -> ScannedMacroEstimate? {
        let normalized = ocrText.replacingOccurrences(of: "\n", with: " ")

        func extractInt(patterns: [String]) -> Int? {
            for pattern in patterns {
                if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                   let match = regex.firstMatch(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)),
                   match.numberOfRanges > 1,
                   let range = Range(match.range(at: 1), in: normalized) {
                    return Int(normalized[range])
                }
            }
            return nil
        }

        let calories = extractInt(patterns: [#"calories\s*[:\-]?\s*(\d{2,4})"#])
        let protein = extractInt(patterns: [#"protein\s*[:\-]?\s*(\d{1,3})\s*g?"#])
        let carbs = extractInt(patterns: [#"total\s*carb(?:ohydrate)?s?\s*[:\-]?\s*(\d{1,3})\s*g?"#, #"carbs?\s*[:\-]?\s*(\d{1,3})\s*g?"#])
        let fat = extractInt(patterns: [#"total\s*fat\s*[:\-]?\s*(\d{1,3})\s*g?"#, #"fat\s*[:\-]?\s*(\d{1,3})\s*g?"#])
        let sodium = extractInt(patterns: [#"sodium\s*[:\-]?\s*(\d{1,4})\s*mg?"#])

        guard calories != nil || protein != nil || carbs != nil || fat != nil else { return nil }

        let p = protein ?? 0
        let c = carbs ?? 0
        let f = fat ?? 0
        let computedCals = calories ?? (p * 4 + c * 4 + f * 9)

        return ScannedMacroEstimate(
            title: "Scanned Nutrition Label",
            calories: computedCals,
            proteinGrams: p,
            carbsGrams: c,
            fatGrams: f,
            sodiumMg: sodium,
            sourceMode: "On-Device Vision OCR",
            confidenceLabel: "High (Printed Label)",
            exifStripped: true,
            detectedItems: ["Extracted on-device via Apple Vision — zero cloud upload"]
        )
    }
}

/// Handles all three SENTINEL camera macro capture pipelines:
/// 1) 100% offline Apple Vision OCR on Nutrition Facts labels
/// 2) Barcode lookup (offline commissary/MRE cache + Open Food Facts)
/// 3) OPSEC EXIF-stripped plated meal photo analysis via SENTINEL Vision backend
@MainActor
public final class MealVisionScannerService: ObservableObject {
    @Published public var isAnalyzing: Bool = false
    @Published public var lastEstimate: ScannedMacroEstimate?
    @Published public var statusMessage: String?

    private let backendBaseURL: URL

    /// Local offline cache of common Marine commissary / field items so barcode lookup works with zero signal.
    private let offlineBarcodeCache: [String: ScannedMacroEstimate] = [
        "888849000018": ScannedMacroEstimate(title: "Quest Protein Bar (Cookies & Cream)", calories: 190, proteinGrams: 21, carbsGrams: 21, fatGrams: 8, sodiumMg: 210, sourceMode: "Offline Barcode Cache", confidenceLabel: "Exact (UPC)", exifStripped: true, detectedItems: ["1 bar (60g)"]),
        "811620021920": ScannedMacroEstimate(title: "Fairlife Core Power Elite (42g)", calories: 230, proteinGrams: 42, carbsGrams: 8, fatGrams: 3, sodiumMg: 260, sourceMode: "Offline Barcode Cache", confidenceLabel: "Exact (UPC)", exifStripped: true, detectedItems: ["14 fl oz bottle"]),
        "722252100900": ScannedMacroEstimate(title: "Clif Energy Bar (Chocolate Chip)", calories: 250, proteinGrams: 10, carbsGrams: 44, fatGrams: 5, sodiumMg: 150, sourceMode: "Offline Barcode Cache", confidenceLabel: "Exact (UPC)", exifStripped: true, detectedItems: ["1 bar (68g)"]),
        "000000000001": ScannedMacroEstimate(title: "MRE Menu #1 (Chili w/ Beans Ration)", calories: 1250, proteinGrams: 44, carbsGrams: 165, fatGrams: 45, sodiumMg: 1950, sourceMode: "Offline Military Ration Cache", confidenceLabel: "Exact (NSN)", exifStripped: true, detectedItems: ["Full MRE ration pouch"])
    ]

    public init(backendBaseURL: URL = URL(string: "http://localhost:8787")!) {
        self.backendBaseURL = backendBaseURL
    }

    #if canImport(UIKit)
    /// Re-renders a UIImage into a clean JPEG buffer with 100% of EXIF, GPS, and camera metadata stripped.
    public static func stripEXIFMetadata(from image: UIImage, maxDimension: CGFloat = 1024) -> Data? {
        let scale = min(1.0, maxDimension / max(image.size.width, image.size.height))
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let cleanImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return cleanImage.jpegData(compressionQuality: 0.78)
    }

    /// Runs 100% on-device Apple Vision OCR on a Nutrition Facts photo (works completely offline).
    public func scanNutritionLabel(image: UIImage) async {
        isAnalyzing = true
        defer { isAnalyzing = false }
        #if canImport(Vision)
        guard let cgImage = image.cgImage else {
            statusMessage = "Unable to read image buffer."
            return
        }
        let text: String = await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { req, _ in
                let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
                let joined = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                continuation.resume(returning: joined)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }

        if let parsed = NutritionLabelParser.parse(ocrText: text) {
            lastEstimate = parsed
            statusMessage = "Nutrition label extracted on-device (offline)."
        } else {
            statusMessage = "Could not detect macros clearly. Try brighter lighting or enter manually."
        }
        #else
        statusMessage = "Vision framework unavailable on this target."
        #endif
    }

    /// Strips EXIF/GPS metadata on-device and sends compressed plate photo to SENTINEL Vision endpoint.
    public func analyzePlatedMeal(image: UIImage, mealHint: String = "", offlineOnly: Bool) async {
        if offlineOnly {
            statusMessage = "Offline-Only Field Mode is enabled. Use On-Device Label OCR or Offline Barcode Cache."
            return
        }
        guard let cleanJPEG = Self.stripEXIFMetadata(from: image) else {
            statusMessage = "Failed to sanitize image EXIF metadata."
            return
        }

        isAnalyzing = true
        defer { isAnalyzing = false }

        let endpoint = backendBaseURL.appendingPathComponent("api/v1/nutrition/analyze-photo")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("true", forHTTPHeaderField: "X-OPSEC-EXIF-Stripped")
        request.timeoutInterval = 12.0

        let body: [String: Any] = [
            "imageBase64": cleanJPEG.base64EncodedString(),
            "mealHint": mealHint,
            "opsecExifStripped": true
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let decoded = try JSONDecoder().decode(ScannedMacroEstimate.self, from: data)
            lastEstimate = decoded
            statusMessage = "Plate analyzed (EXIF/GPS stripped prior to upload)."
        } catch {
            statusMessage = "Vision backend unreachable — using editable estimate. Verify macros before saving."
            lastEstimate = ScannedMacroEstimate(
                title: mealHint.isEmpty ? "Scanned Plated Meal" : mealHint,
                calories: 640,
                proteinGrams: 50,
                carbsGrams: 68,
                fatGrams: 16,
                sodiumMg: 780,
                sourceMode: "Offline Fallback Estimate",
                confidenceLabel: "Editable Estimate",
                exifStripped: true,
                detectedItems: ["Review & adjust serving multiplier before logging"]
            )
        }
    }
    #endif

    /// Looks up UPC/EAN barcode in local offline cache first, then Open Food Facts public API.
    public func lookupBarcode(_ code: String, offlineOnly: Bool) async {
        let cleaned = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if let cached = offlineBarcodeCache[cleaned] {
            lastEstimate = cached
            statusMessage = "Matched in offline military/commissary cache."
            return
        }

        if offlineOnly {
            statusMessage = "Barcode \(cleaned) not in offline cache (Offline-Only mode active)."
            return
        }

        isAnalyzing = true
        defer { isAnalyzing = false }

        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(cleaned).json") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let product = json["product"] as? [String: Any],
               let nutriments = product["nutriments"] as? [String: Any] {
                let name = (product["product_name"] as? String) ?? "Packaged Food (\(cleaned))"
                let kcal = Int((nutriments["energy-kcal_serving"] as? Double) ?? (nutriments["energy-kcal_100g"] as? Double) ?? 220)
                let p = Int((nutriments["proteins_serving"] as? Double) ?? (nutriments["proteins_100g"] as? Double) ?? 12)
                let c = Int((nutriments["carbohydrates_serving"] as? Double) ?? (nutriments["carbohydrates_100g"] as? Double) ?? 24)
                let f = Int((nutriments["fat_serving"] as? Double) ?? (nutriments["fat_100g"] as? Double) ?? 8)
                let na = Int(((nutriments["sodium_serving"] as? Double) ?? (nutriments["sodium_100g"] as? Double) ?? 0.25) * 1000)

                lastEstimate = ScannedMacroEstimate(
                    title: name,
                    calories: kcal,
                    proteinGrams: p,
                    carbsGrams: c,
                    fatGrams: f,
                    sodiumMg: na,
                    sourceMode: "Open Food Facts (UPC)",
                    confidenceLabel: "Exact (Barcode)",
                    exifStripped: true,
                    detectedItems: ["UPC \(cleaned) — per serving"]
                )
                statusMessage = "Matched barcode \(cleaned)."
            } else {
                statusMessage = "Barcode \(cleaned) not found in Open Food Facts. Try Label OCR."
            }
        } catch {
            statusMessage = "Network lookup unavailable. Use On-Device Label OCR instead."
        }
    }
}
