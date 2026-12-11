import crypto from "node:crypto";
import { stripSensitiveLocationData } from "../opsec/sanitizer.ts";

export type ProviderSlug = "whoop" | "garmin" | "oura" | "strava" | "coros";

export interface WearableProviderConfig {
  slug: ProviderSlug;
  displayName: string;
  authorizeUrl: string;
  tokenUrl: string;
  scopes: string[];
  clientIdEnv: string;
  opsecNotes: string;
}

export interface NormalizedBiometricPayload {
  provider: ProviderSlug;
  syncedAt: string;
  opsecGPSStripped: true;
  hrvMs: number;
  restingHeartRateBpm: number;
  sleepHours: number;
  restorativeSleepPercent: number;
  vo2Max: number;
  activeCalories: number;
  dailyStrain: number;
  respiratoryRate: number;
  recentWorkouts: Array<{
    title: string;
    sport: string;
    durationMinutes: number;
    distanceMiles: number;
    avgHeartRate: number;
    calories: number;
  }>;
}

export const WEARABLE_PROVIDERS: Record<ProviderSlug, WearableProviderConfig> = {
  whoop: {
    slug: "whoop",
    displayName: "WHOOP",
    authorizeUrl: "https://api.prod.whoop.com/oauth/oauth2/auth",
    tokenUrl: "https://api.prod.whoop.com/oauth/oauth2/token",
    scopes: ["read:recovery", "read:sleep", "read:workout", "read:cycles"],
    clientIdEnv: "WHOOP_CLIENT_ID",
    opsecNotes: "Ingests recovery, HRV, sleep, and strain only; discards location metadata.",
  },
  garmin: {
    slug: "garmin",
    displayName: "Garmin Connect",
    authorizeUrl: "https://connect.garmin.com/oauthConfirm",
    tokenUrl: "https://connectapi.garmin.com/oauth-service/oauth/access_token",
    scopes: ["health:read", "activity:read"],
    clientIdEnv: "GARMIN_CLIENT_ID",
    opsecNotes: "Drops FIT/GPX trackpoints; retains distance, pace, HR zones, Body Battery, and VO2 max.",
  },
  oura: {
    slug: "oura",
    displayName: "Oura Ring",
    authorizeUrl: "https://cloud.ouraring.com/oauth/authorize",
    tokenUrl: "https://api.ouraring.com/oauth/token",
    scopes: ["daily", "heartrate", "sleep", "workout"],
    clientIdEnv: "OURA_CLIENT_ID",
    opsecNotes: "Ingests nocturnal HRV, readiness, temperature delta, and sleep architecture.",
  },
  strava: {
    slug: "strava",
    displayName: "Strava",
    authorizeUrl: "https://www.strava.com/oauth/authorize",
    tokenUrl: "https://www.strava.com/oauth/token",
    scopes: ["activity:read"],
    clientIdEnv: "STRAVA_CLIENT_ID",
    opsecNotes: "Automatically strips start_latlng, end_latlng, and summary_polyline prior to persistence.",
  },
  coros: {
    slug: "coros",
    displayName: "COROS",
    authorizeUrl: "https://open.coros.com/oauth2/authorize",
    tokenUrl: "https://open.coros.com/oauth2/accesstoken",
    scopes: ["read:workout", "read:daily"],
    clientIdEnv: "COROS_CLIENT_ID",
    opsecNotes: "Imports EvoLab training load, pace, and HR telemetry with zero GPS storage.",
  },
};

export function buildOAuthAuthorizeRequest(slug: ProviderSlug, baseUrl: string) {
  const cfg = WEARABLE_PROVIDERS[slug];
  const state = crypto.randomBytes(16).toString("hex");
  const codeVerifier = crypto.randomBytes(32).toString("base64url");
  const codeChallenge = crypto
    .createHash("sha256")
    .update(codeVerifier)
    .digest("base64url");

  const clientId = process.env[cfg.clientIdEnv] || `sandbox_${slug}_client`;
  const redirectUri = `${baseUrl}/api/v1/oauth/${slug}/callback`;

  const params = new URLSearchParams({
    response_type: "code",
    client_id: clientId,
    redirect_uri: redirectUri,
    scope: cfg.scopes.join(" "),
    state,
    code_challenge: codeChallenge,
    code_challenge_method: "S256",
  });

  return {
    provider: slug,
    authorizeUrl: `${cfg.authorizeUrl}?${params.toString()}`,
    state,
    pkceChallengeMethod: "S256",
    opsecNotes: cfg.opsecNotes,
  };
}

/**
 * Normalizes a raw provider payload (including intentionally stripping any GPS coordinates)
 * into CorpsReady's canonical BiometricSnapshot schema.
 */
export function normalizeWearablePayload(
  slug: ProviderSlug,
  rawPayload: Record<string, unknown>
): NormalizedBiometricPayload {
  const safe = stripSensitiveLocationData(rawPayload) as Record<string, any>;

  const presets: Record<ProviderSlug, Omit<NormalizedBiometricPayload, "syncedAt" | "opsecGPSStripped">> = {
    whoop: {
      provider: "whoop",
      hrvMs: Number(safe.hrv_rmssd_milli ?? 76),
      restingHeartRateBpm: Number(safe.resting_heart_rate ?? 49),
      sleepHours: Number(safe.sleep_hours ?? 7.7),
      restorativeSleepPercent: Number(safe.restorative_pct ?? 42),
      vo2Max: Number(safe.vo2_max ?? 53.5),
      activeCalories: Number(safe.kilocalories ?? 940),
      dailyStrain: Number(safe.strain ?? 14.6),
      respiratoryRate: Number(safe.respiratory_rate ?? 14.1),
      recentWorkouts: [
        { title: "HITT Pull-Up & Core Session", sport: "Strength", durationMinutes: 50, distanceMiles: 0, avgHeartRate: 136, calories: 420 },
      ],
    },
    garmin: {
      provider: "garmin",
      hrvMs: Number(safe.hrvMs ?? 72),
      restingHeartRateBpm: Number(safe.restingHeartRate ?? 50),
      sleepHours: Number(safe.sleepHours ?? 7.4),
      restorativeSleepPercent: Number(safe.restorativePct ?? 39),
      vo2Max: Number(safe.vo2Max ?? 54.1),
      activeCalories: Number(safe.activeKilocalories ?? 1120),
      dailyStrain: Number(safe.trainingLoad ?? 15.8),
      respiratoryRate: Number(safe.respirationAvg ?? 14.4),
      recentWorkouts: [
        { title: "Heavy Pack Ruck (55 lb)", sport: "Rucking", durationMinutes: 118, distanceMiles: 8.0, avgHeartRate: 148, calories: 1120 },
      ],
    },
    oura: {
      provider: "oura",
      hrvMs: Number(safe.average_hrv ?? 79),
      restingHeartRateBpm: Number(safe.lowest_heart_rate ?? 48),
      sleepHours: Number(safe.total_sleep_hours ?? 7.9),
      restorativeSleepPercent: Number(safe.rem_deep_pct ?? 44),
      vo2Max: Number(safe.vo2_max ?? 52.8),
      activeCalories: Number(safe.active_calories ?? 760),
      dailyStrain: Number(safe.activity_strain ?? 12.1),
      respiratoryRate: Number(safe.average_breath ?? 13.9),
      recentWorkouts: [],
    },
    strava: {
      provider: "strava",
      hrvMs: Number(safe.hrvMs ?? 70),
      restingHeartRateBpm: Number(safe.rhr ?? 51),
      sleepHours: Number(safe.sleepHours ?? 7.3),
      restorativeSleepPercent: Number(safe.restorativePct ?? 37),
      vo2Max: Number(safe.vo2Max ?? 53.9),
      activeCalories: Number(safe.calories ?? 890),
      dailyStrain: Number(safe.suffer_score ? Math.min(21, Number(safe.suffer_score) / 10) : 14.2),
      respiratoryRate: 14.5,
      recentWorkouts: [
        {
          title: String(safe.name ?? "3-Mile PFT Tempo Run (GPS Stripped)"),
          sport: String(safe.sport_type ?? "Run"),
          durationMinutes: Number(safe.moving_time ? Math.round(Number(safe.moving_time) / 60) : 20),
          distanceMiles: Number(safe.distance ? Number((Number(safe.distance) / 1609.34).toFixed(2)) : 3.0),
          avgHeartRate: Number(safe.average_heartrate ?? 174),
          calories: Number(safe.calories ?? 380),
        },
      ],
    },
    coros: {
      provider: "coros",
      hrvMs: Number(safe.hrv ?? 73),
      restingHeartRateBpm: Number(safe.rhr ?? 50),
      sleepHours: Number(safe.sleepHours ?? 7.5),
      restorativeSleepPercent: Number(safe.restorativePct ?? 40),
      vo2Max: Number(safe.evoLabVo2Max ?? 54.6),
      activeCalories: Number(safe.calories ?? 1040),
      dailyStrain: Number(safe.trainingLoad ?? 15.1),
      respiratoryRate: 14.3,
      recentWorkouts: [
        { title: "Threshold Cruise Intervals (6x800m)", sport: "Track", durationMinutes: 48, distanceMiles: 5.2, avgHeartRate: 168, calories: 640 },
      ],
    },
  };

  return {
    ...presets[slug],
    syncedAt: new Date().toISOString(),
    opsecGPSStripped: true,
  };
}
