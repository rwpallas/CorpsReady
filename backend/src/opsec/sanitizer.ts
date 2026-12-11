/**
 * OPSEC Sanitizer for COTS wearable payloads.
 * Strips GPS coordinates, route polylines, base/city locations, and unit identifiers
 * before biometric summaries ever leave the connector or reach on-device storage.
 */

const FORBIDDEN_LOCATION_KEYS = new Set([
  "lat",
  "lng",
  "lon",
  "latitude",
  "longitude",
  "start_latlng",
  "end_latlng",
  "summary_polyline",
  "polyline",
  "map",
  "gps",
  "location",
  "location_city",
  "location_state",
  "location_country",
  "geo",
  "route",
  "waypoints",
  "base_name",
  "unit_uic",
]);

export function stripSensitiveLocationData<T>(input: T): T {
  if (Array.isArray(input)) {
    return input.map((item) => stripSensitiveLocationData(item)) as unknown as T;
  }
  if (input !== null && typeof input === "object") {
    const out: Record<string, unknown> = {};
    for (const [key, value] of Object.entries(input as Record<string, unknown>)) {
      if (FORBIDDEN_LOCATION_KEYS.has(key.toLowerCase())) {
        continue;
      }
      out[key] = stripSensitiveLocationData(value);
    }
    return out as T;
  }
  return input;
}

export function containsLocationKeys(input: unknown): boolean {
  if (Array.isArray(input)) {
    return input.some((item) => containsLocationKeys(item));
  }
  if (input !== null && typeof input === "object") {
    for (const [key, value] of Object.entries(input as Record<string, unknown>)) {
      if (FORBIDDEN_LOCATION_KEYS.has(key.toLowerCase())) {
        return true;
      }
      if (containsLocationKeys(value)) {
        return true;
      }
    }
  }
  return false;
}
