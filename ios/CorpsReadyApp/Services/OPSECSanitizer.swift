import Foundation
import CryptoKit

/// Enforces military OPSEC guarantees across all ingested wearable telemetry and local exports.
/// - Removes geographic coordinates, polylines, elevation tracks tied to bases, and device location metadata.
/// - Provides AES-GCM authenticated encryption for offline field payloads.
public enum OPSECSanitizer {
    private static let forbiddenLocationKeys: Set<String> = [
        "lat", "lng", "lon", "latitude", "longitude",
        "start_latlng", "end_latlng", "summary_polyline", "polyline",
        "map", "gps", "location", "location_city", "location_state",
        "location_country", "geo", "route", "waypoints", "base_name", "unit_uic"
    ]

    /// Recursively strips all GPS, route, and unit-identifying fields from raw wearable JSON dictionaries.
    public static func stripSensitiveFields(from payload: [String: Any]) -> [String: Any] {
        var sanitized: [String: Any] = [:]
        for (key, value) in payload {
            if forbiddenLocationKeys.contains(key.lowercased()) {
                continue
            }
            if let nestedDict = value as? [String: Any] {
                sanitized[key] = stripSensitiveFields(from: nestedDict)
            } else if let nestedArray = value as? [[String: Any]] {
                sanitized[key] = nestedArray.map { stripSensitiveFields(from: $0) }
            } else {
                sanitized[key] = value
            }
        }
        return sanitized
    }

    /// Encrypts serialized offline payloads using AES-256-GCM before persisting outside SwiftData.
    public static func encryptOfflineData(_ plaintext: Data, using key: SymmetricKey) throws -> Data {
        let sealedBox = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealedBox.combined else {
            throw NSError(domain: "OPSECSanitizer", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to seal payload"])
        }
        return combined
    }

    public static func decryptOfflineData(_ ciphertext: Data, using key: SymmetricKey) throws -> Data {
        let sealedBox = try AES.GCM.SealedBox(combined: ciphertext)
        return try AES.GCM.open(sealedBox, using: key)
    }
}
