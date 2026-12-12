import SwiftUI
#if canImport(PhotosUI)
import PhotosUI
#endif

public struct MealScannerSheetView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    @StateObject private var scanner = MealVisionScannerService()

    @State private var mode: MealScanMode = .platePhoto
    @State private var barcodeInput: String = ""
    @State private var mealHint: String = ""
    @State private var servingMultiplier: Double = 1.0
    #if canImport(PhotosUI)
    @State private var selectedPhotoItem: PhotosPickerItem?
    #endif

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Capture Mode", selection: $mode) {
                        ForEach(MealScanMode.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    // OPSEC Guarantee Banner
                    HStack(spacing: 8) {
                        Image(systemName: "camera.metering.spot")
                            .foregroundStyle(TacticalTheme.olive)
                        Text(mode == .labelOCR
                             ? "100% On-Device Apple Vision OCR — works offline with zero cloud upload."
                             : mode == .barcode
                             ? "Checks offline military/commissary cache first, then Open Food Facts."
                             : "EXIF & GPS metadata are stripped on-device before any plate analysis.")
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tacticalCard(borderColor: TacticalTheme.olive.opacity(0.45))

                    if mode == .barcode {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("SCAN OR ENTER UPC BARCODE")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)
                            TextField("e.g., 888849000018 (Quest Bar)", text: $barcodeInput)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                            Button("Lookup Barcode") {
                                Task {
                                    await scanner.lookupBarcode(barcodeInput, offlineOnly: coordinator.profile.offlineOnlyMode)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TacticalTheme.scarlet)
                        }
                        .tacticalCard()
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(mode == .labelOCR ? "SNAP NUTRITION FACTS LABEL" : "SNAP PLATED MEAL / DFAC TRAY")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(TacticalTheme.gold)

                            if mode == .platePhoto {
                                TextField("Optional meal note (e.g., DFAC chicken & rice)", text: $mealHint)
                                    .textFieldStyle(.roundedBorder)
                            }

                            #if canImport(PhotosUI) && canImport(UIKit)
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Label(mode == .labelOCR ? "Capture / Select Label Photo" : "Capture / Select Meal Photo", systemImage: "camera.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TacticalTheme.scarlet)
                            .onChange(of: selectedPhotoItem) { _, newItem in
                                Task {
                                    guard let data = try? await newItem?.loadTransferable(type: Data.self),
                                          let uiImage = UIImage(data: data) else { return }
                                    if mode == .labelOCR {
                                        await scanner.scanNutritionLabel(image: uiImage)
                                    } else {
                                        await scanner.analyzePlatedMeal(image: uiImage, mealHint: mealHint, offlineOnly: coordinator.profile.offlineOnlyMode)
                                    }
                                }
                            }
                            #endif
                        }
                        .tacticalCard()
                    }

                    if scanner.isAnalyzing {
                        ProgressView("Analyzing macros...")
                            .tint(TacticalTheme.gold)
                    }

                    if let msg = scanner.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(TacticalTheme.textSecondary)
                    }

                    if let est = scanner.lastEstimate {
                        let cals = Int((Double(est.calories) * servingMultiplier).rounded())
                        let p = Int((Double(est.proteinGrams) * servingMultiplier).rounded())
                        let c = Int((Double(est.carbsGrams) * servingMultiplier).rounded())
                        let f = Int((Double(est.fatGrams) * servingMultiplier).rounded())

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(est.title)
                                    .font(.headline)
                                    .foregroundStyle(TacticalTheme.textPrimary)
                                Spacer()
                                Text(est.confidenceLabel)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(TacticalTheme.readyGreen)
                            }

                            Text("\(cals) kcal • P \(p)g • C \(c)g • F \(f)g")
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundStyle(TacticalTheme.gold)

                            HStack {
                                Text("Portion: \(String(format: "%.1fx", servingMultiplier))")
                                    .font(.caption.monospacedDigit())
                                Slider(value: $servingMultiplier, in: 0.5...2.5, step: 0.25)
                                    .tint(TacticalTheme.gold)
                            }

                            Button("Confirm & Log to Daily Macros") {
                                coordinator.addMeal(MealEntry(
                                    name: est.title,
                                    category: .lunch,
                                    calories: cals,
                                    proteinGrams: p,
                                    carbsGrams: c,
                                    fatGrams: f
                                ))
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(TacticalTheme.olive)
                            .frame(maxWidth: .infinity)
                        }
                        .tacticalCard(borderColor: TacticalTheme.gold.opacity(0.5))
                    }
                }
                .padding()
            }
            .background(TacticalTheme.background)
            .navigationTitle("Scan Meal")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(TacticalTheme.gold)
                }
            }
        }
    }
}
