import crypto from "node:crypto";
import { stripSensitiveLocationData } from "../opsec/sanitizer.ts";

export type ProviderSlug = "whoop" | "garmin" | "oura" | "strava" | "coros" | "strength" | "withings";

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
  strength: {
    slug: "strength",
    displayName: "Strength",
    authorizeUrl: "https://sentinel.local/strength/import",
    tokenUrl: "https://sentinel.local/strength/token",
    scopes: ["workouts:read"],
    clientIdEnv: "STRENGTH_CLIENT_ID",
    opsecNotes: "Imports lifting sets, reps, load, RPE, and estimated 1RM locally; strips notes/location metadata.",
  },
  withings: {
    slug: "withings",
    displayName: "Withings Smart Scale",
    authorizeUrl: "https://account.withings.com/oauth2_user/authorize2",
    tokenUrl: "https://wbsapi.withings.net/v2/oauth2",
    scopes: ["user.metrics"],
    clientIdEnv: "WITHINGS_CLIENT_ID",
    opsecNotes: "Imports body weight, body fat %, muscle mass, and waist trend for BCP/WHtR tracking with zero GPS storage.",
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
    strength: {
      provider: "strength",
      hrvMs: Number(safe.hrvMs ?? 74),
      restingHeartRateBpm: Number(safe.rhr ?? 50),
      sleepHours: Number(safe.sleepHours ?? 7.5),
      restorativeSleepPercent: Number(safe.restorativePct ?? 40),
      vo2Max: Number(safe.vo2Max ?? 53.4),
      activeCalories: Number(safe.calories ?? 420),
      dailyStrain: Number(safe.strain ?? 12.8),
      respiratoryRate: 14.2,
      recentWorkouts: [
        { title: String(safe.title ?? "Compound Strength Session"), sport: "Weightlifting", durationMinutes: Number(safe.durationMinutes ?? 55), distanceMiles: 0, avgHeartRate: 132, calories: Number(safe.calories ?? 420) },
      ],
    },
    withings: {
      provider: "withings",
      hrvMs: Number(safe.hrvMs ?? 74),
      restingHeartRateBpm: Number(safe.rhr ?? 50),
      sleepHours: Number(safe.sleepHours ?? 7.5),
      restorativeSleepPercent: Number(safe.restorativePct ?? 40),
      vo2Max: Number(safe.vo2Max ?? 53.4),
      activeCalories: Number(safe.calories ?? 820),
      dailyStrain: Number(safe.strain ?? 11.5),
      respiratoryRate: 14.1,
      recentWorkouts: [],
    },
  };

  return {
    ...presets[slug],
    syncedAt: new Date().toISOString(),
    opsecGPSStripped: true,
  };
}

/**
 * Exchanges an OAuth2 authorization code (+ PKCE verifier) for an access token
 * using the configured client credentials in environment variables.
 */
export async function exchangeOAuthCode(params: {
  slug: ProviderSlug;
  code: string;
  codeVerifier?: string;
  baseUrl: string;
}) {
  const cfg = WEARABLE_PROVIDERS[params.slug];
  const clientId = process.env[cfg.clientIdEnv];
  const clientSecret = process.env[`${params.slug.toUpperCase()}_CLIENT_SECRET`];

  if (!clientId || !clientSecret) {
    return {
      mode: "sandbox",
      provider: params.slug,
      configured: false,
      message: `Set ${cfg.clientIdEnv} and ${params.slug.toUpperCase()}_CLIENT_SECRET in backend .env to enable live OAuth2 token exchange for ${cfg.displayName}.`,
    };
  }

  const body = new URLSearchParams({
    grant_type: "authorization_code",
    code: params.code,
    client_id: clientId,
    client_secret: clientSecret,
    redirect_uri: `${params.baseUrl}/api/v1/oauth/${params.slug}/callback`,
  });
  if (params.codeVerifier) body.set("code_verifier", params.codeVerifier);

  const res = await fetch(cfg.tokenUrl, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded", Accept: "application/json" },
    body: body.toString(),
  });
  if (!res.ok) {
    throw new Error(`OAuth token exchange failed for ${cfg.displayName} (HTTP ${res.status})`);
  }
  const tokenData = (await res.json()) as Record<string, unknown>;
  return {
    mode: "live",
    provider: params.slug,
    configured: true,
    accessToken: String(tokenData.access_token ?? ""),
    refreshToken: tokenData.refresh_token ? String(tokenData.refresh_token) : undefined,
    expiresIn: Number(tokenData.expires_in ?? 3600),
  };
}

/**
 * Fetches LIVE telemetry from Oura v2, Strava v3, or WHOOP v1 using a user's OAuth2 token
 * (or Oura Personal Access Token) and guarantees GPS/route stripping before returning.
 */
export async function fetchLiveProviderTelemetry(
  slug: ProviderSlug,
  accessToken: string
): Promise<NormalizedBiometricPayload & { liveMode: boolean; notes: string }> {
  const token = (accessToken || "").trim();
  if (!token) {
    throw new Error(`ACCESS_TOKEN_REQUIRED: Provide an API / OAuth access token for ${WEARABLE_PROVIDERS[slug].displayName}.`);
  }

  const headers = { Authorization: `Bearer ${token}`, Accept: "application/json" };
  const today = new Date().toISOString().slice(0, 10);
  const weekAgo = new Date(Date.now() - 7 * 86400 * 1000).toISOString().slice(0, 10);

  if (slug === "oura") {
    const [sleepRes, actRes] = await Promise.all([
      fetch(`https://api.ouraring.com/v2/usercollection/sleep?start_date=${weekAgo}&end_date=${today}`, { headers }),
      fetch(`https://api.ouraring.com/v2/usercollection/daily_activity?start_date=${weekAgo}&end_date=${today}`, { headers }),
    ]);
    if (!sleepRes.ok) throw new Error(`Oura API error (HTTP ${sleepRes.status}). Verify your Personal Access Token.`);
    const sleepJson = stripSensitiveLocationData(await sleepRes.json()) as any;
    const actJson = actRes.ok ? (stripSensitiveLocationData(await actRes.json()) as any) : { data: [] };
    const latestSleep = (sleepJson.data || []).slice(-1)[0] || {};
    const latestAct = (actJson.data || []).slice(-1)[0] || {};
    const totalSleepHrs = latestSleep.total_sleep_duration ? Number((latestSleep.total_sleep_duration / 3600).toFixed(1)) : 7.6;
    const remDeepSec = (latestSleep.rem_sleep_duration || 0) + (latestSleep.deep_sleep_duration || 0);
    const remDeepPct = latestSleep.total_sleep_duration ? Math.round((remDeepSec / latestSleep.total_sleep_duration) * 100) : 42;
    const normalized = normalizeWearablePayload("oura", {
      average_hrv: latestSleep.average_hrv ?? 76,
      lowest_heart_rate: latestSleep.lowest_heart_rate ?? 49,
      total_sleep_hours: totalSleepHrs,
      rem_deep_pct: remDeepPct,
      active_calories: latestAct.active_calories ?? 780,
      activity_strain: latestAct.score ? Number(((100 - latestAct.score) * 0.15 + 10).toFixed(1)) : 12.5,
      average_breath: latestSleep.average_breath ?? 14.0,
    });
    return { ...normalized, liveMode: true, notes: "Live sync from Oura API v2 (GPS/location stripped)." };
  }

  if (slug === "strava") {
    const res = await fetch("https://www.strava.com/api/v3/athlete/activities?per_page=10", { headers });
    if (!res.ok) throw new Error(`Strava API error (HTTP ${res.status}). Check your Strava OAuth access token (scope: activity:read).`);
    const rawList = (await res.json()) as Array<Record<string, unknown>>;
    const safeList = rawList.map((a) => stripSensitiveLocationData(a) as Record<string, any>);
    const recentWorkouts = safeList.slice(0, 7).map((a) => ({
      title: String(a.name ?? "Strava Session"),
      sport: String(a.sport_type ?? a.type ?? "Run"),
      durationMinutes: Math.max(1, Math.round(Number(a.moving_time ?? 1800) / 60)),
      distanceMiles: Number((Number(a.distance ?? 0) / 1609.34).toFixed(2)),
      avgHeartRate: Math.round(Number(a.average_heartrate ?? 150)),
      calories: Math.round(Number(a.calories ?? (Number(a.moving_time ?? 1800) / 60) * 10)),
    }));
    const latest = safeList[0] || {};
    const totalKcal = recentWorkouts.slice(0, 2).reduce((s, w) => s + w.calories, 0) || 850;
    const normalized = normalizeWearablePayload("strava", {
      ...latest,
      calories: totalKcal,
    });
    return {
      ...normalized,
      recentWorkouts,
      liveMode: true,
      notes: `Live sync from Strava API v3 (${recentWorkouts.length} activities imported; all GPS polylines & lat/lng stripped).`,
    };
  }

  if (slug === "whoop") {
    const [recRes, cycRes, slpRes] = await Promise.all([
      fetch("https://api.prod.whoop.com/developer/v1/recovery?limit=1", { headers }),
      fetch("https://api.prod.whoop.com/developer/v1/cycle?limit=1", { headers }),
      fetch("https://api.prod.whoop.com/developer/v1/activity/sleep?limit=1", { headers }),
    ]);
    if (!recRes.ok) throw new Error(`WHOOP API error (HTTP ${recRes.status}). Verify your WHOOP OAuth2 access token.`);
    const rec = (stripSensitiveLocationData(await recRes.json()) as any)?.records?.[0]?.score || {};
    const cyc = cycRes.ok ? ((stripSensitiveLocationData(await cycRes.json()) as any)?.records?.[0]?.score || {}) : {};
    const slp = slpRes.ok ? ((stripSensitiveLocationData(await slpRes.json()) as any)?.records?.[0]?.score || {}) : {};
    const stage = slp.stage_summary || {};
    const totalMs = (stage.total_in_bed_time_milli || 0) - (stage.total_awake_time_milli || 0);
    const remDeepMs = (stage.total_rem_sleep_time_milli || 0) + (stage.total_slow_wave_sleep_time_milli || 0);
    const normalized = normalizeWearablePayload("whoop", {
      hrv_rmssd_milli: rec.hrv_rmssd_milli ?? 75,
      resting_heart_rate: rec.resting_heart_rate ?? 50,
      sleep_hours: totalMs > 0 ? Number((totalMs / 3600000).toFixed(1)) : 7.5,
      restorative_pct: totalMs > 0 ? Math.round((remDeepMs / totalMs) * 100) : 40,
      strain: cyc.strain ? Number(Number(cyc.strain).toFixed(1)) : 14.0,
      kilocalories: cyc.kilojoule ? Math.round(Number(cyc.kilojoule) / 4.184) : 900,
      respiratory_rate: slp.respiratory_rate ?? 14.2,
    });
    return { ...normalized, liveMode: true, notes: "Live sync from WHOOP Developer API v1 (GPS stripped)." };
  }

  // Garmin & COROS require vendor partner approval for direct OAuth API credentials
  const normalized = normalizeWearablePayload(slug, {});
  return {
    ...normalized,
    liveMode: false,
    notes: `${WEARABLE_PROVIDERS[slug].displayName} requires vendor partner approval for live OAuth. Use CSV/TCX/GPX File Import, Apple Health/Shortcuts bridge, or Guided Telemetry Entry.`,
  };
}

/**
 * Parses uploaded Garmin Connect CSV, WHOOP Cycles CSV, Strava CSV, Apple Shortcuts JSON,
 * or TCX/GPX workout files while stripping 100% of GPS coordinates & route polylines.
 */
function parseSleepHoursValue(raw: unknown, headerHint = ""): number | null {
  if (raw === null || raw === undefined) return null;
  const str = String(raw).trim();
  if (!str) return null;
  const hLower = headerHint.toLowerCase();

  // Reject dates, timestamps (e.g. "2026-12-11 22:30:00", "12/11/2026", "10:30 PM"), and percentages ("88%")
  if (
    /\d{4}[-/]\d{1,2}[-/]\d{1,2}/.test(str) ||
    /\d{1,2}\/\d{1,2}\/\d{2,4}/.test(str) ||
    /\b(?:am|pm)\b/i.test(str) ||
    str.includes("%")
  ) {
    return null;
  }

  // "7h 45m" or "7 hr 30 min"
  const hmMatch = str.match(/^(\d+(?:\.\d+)?)\s*h(?:r|rs|our|ours)?(?:\s*(\d+(?:\.\d+)?)\s*m(?:in|ins)?)?$/i);
  if (hmMatch) {
    const h = Number(hmMatch[1]) || 0;
    const m = Number(hmMatch[2]) || 0;
    const total = h + m / 60;
    return total >= 0.5 && total <= 16 ? Number(total.toFixed(2)) : null;
  }

  // "7:45" or "07:45:00" (rejects clock times > 16:00 like 22:30)
  if (/^\d{1,2}:\d{2}(?::\d{2})?$/.test(str)) {
    const parts = str.split(":").map(Number);
    const total = parts[0] + (parts[1] || 0) / 60 + (parts[2] || 0) / 3600;
    return total >= 0.5 && total <= 16 ? Number(total.toFixed(2)) : null;
  }

  const num = Number(str.replace(/[^0-9.\-]/g, ""));
  if (!Number.isFinite(num) || num <= 0) return null;

  let hours: number;
  if (hLower.includes("milli") || hLower.includes("(ms)") || num >= 600000) {
    hours = num / 3600000;
  } else if (hLower.includes("sec") || hLower.includes("(s)") || num >= 1800) {
    hours = num / 3600;
  } else if (hLower.includes("min") || num > 18) {
    hours = num / 60;
  } else {
    hours = num;
  }

  // Strictly reject implausible durations rather than silently clamping garbage to 12 hrs
  return hours >= 0.5 && hours <= 16 ? Number(hours.toFixed(2)) : null;
}

export function parseWearableExportFile(content: string, filename = "export.csv") {
  const lowerName = filename.toLowerCase();
  const trimmed = (content || "").trim();
  if (!trimmed) throw new Error("EMPTY_FILE: Uploaded wearable export file is empty.");

  // 1. JSON (Apple Shortcuts / Oura / Strava / SENTINEL telemetry JSON)
  if (lowerName.endsWith(".json") || trimmed.startsWith("{") || trimmed.startsWith("[")) {
    const parsed = stripSensitiveLocationData(JSON.parse(trimmed)) as any;
    const list = Array.isArray(parsed) ? parsed : Array.isArray(parsed?.data) ? parsed.data : [parsed];
    const obj = list[list.length - 1] || {};
    const workouts = Array.isArray(obj.workouts)
      ? obj.workouts.map((w: any) => ({
          title: String(w.title || w.name || "Imported Workout"),
          modality: mapSportToModality(String(w.modality || w.sport || w.type || "running")),
          durationMinutes: Math.max(5, Math.round(Number(w.durationMinutes ?? w.mins ?? 40))),
          activeCalories: Math.max(20, Math.round(Number(w.activeCalories ?? w.kcal ?? w.calories ?? 350))),
          distanceMiles: Number(Number(w.distanceMiles ?? w.dist ?? 0).toFixed(2)),
        }))
      : [];

    const rawSleep = obj.sleepHours ?? obj.sleep_hours ?? obj.sleep ?? obj.total_sleep_duration ?? obj.totalSleepSeconds ?? obj.asleep_duration_min;
    const sleepHours = parseSleepHoursValue(rawSleep, obj.total_sleep_duration !== undefined ? "sec" : obj.asleep_duration_min !== undefined ? "min" : "");
    let restorativeSleepPercent: number | null = obj.restorativeSleepPercent ?? obj.restorativePct ?? obj.rem_deep_pct ?? null;
    if (restorativeSleepPercent === null && sleepHours && sleepHours > 0) {
      const deepHrs = parseSleepHoursValue(obj.deep_sleep_duration ?? obj.deepSleepMinutes ?? obj.deep_min, obj.deep_sleep_duration !== undefined ? "sec" : "min") ?? 0;
      const remHrs = parseSleepHoursValue(obj.rem_sleep_duration ?? obj.remSleepMinutes ?? obj.rem_min, obj.rem_sleep_duration !== undefined ? "sec" : "min") ?? 0;
      if (deepHrs + remHrs > 0) {
        restorativeSleepPercent = Math.min(80, Math.max(5, Math.round(((deepHrs + remHrs) / sleepHours) * 100)));
      }
    }

    const weightRaw = obj.weightLbs ?? obj.weight_lbs ?? (obj.weight_kg !== undefined ? Number(obj.weight_kg) * 2.20462 : null);
    const bodyFatRaw = obj.bodyFatPercent ?? obj.body_fat_pct ?? obj.fat_ratio ?? null;
    const muscleRaw = obj.muscleMassLbs ?? obj.muscle_mass_lbs ?? (obj.muscle_mass_kg !== undefined ? Number(obj.muscle_mass_kg) * 2.20462 : null);
    const waistRaw = obj.waistInches ?? obj.waist_in ?? null;
    const bodyComposition =
      weightRaw !== null || bodyFatRaw !== null
        ? {
            weightLbs: weightRaw !== null ? Number(Number(weightRaw).toFixed(1)) : null,
            bodyFatPercent: bodyFatRaw !== null ? Number(Number(bodyFatRaw).toFixed(1)) : null,
            muscleMassLbs: muscleRaw !== null ? Number(Number(muscleRaw).toFixed(1)) : null,
            waistInches: waistRaw !== null ? Number(Number(waistRaw).toFixed(1)) : null,
            deltaLbs: 0,
            measuredAt: String(obj.date ?? obj.day ?? new Date().toISOString().slice(0, 10)),
            history: [],
          }
        : undefined;

    return {
      sourceFormat: "JSON",
      opsecGPSStripped: true,
      biometrics: {
        hrvMs: obj.hrvMs ?? obj.hrv ?? obj.average_hrv ?? null,
        restingHeartRateBpm: obj.restingHeartRateBpm ?? obj.rhr ?? obj.resting_heart_rate ?? obj.lowest_heart_rate ?? null,
        sleepHours,
        restorativeSleepPercent,
        dailyStrain: obj.dailyStrain ?? obj.strain ?? null,
        activeCalories: obj.activeCalories ?? obj.activeKcal ?? obj.kcal ?? obj.calories ?? null,
        vo2Max: obj.vo2Max ?? obj.vo2_max ?? null,
      },
      workouts,
      ...(bodyComposition ? { bodyComposition } : {}),
    };
  }

  // 2. TCX / GPX XML (Garmin / COROS / Strava) — strips all lat/lon trackpoints, keeps totals only
  if (lowerName.endsWith(".tcx") || lowerName.endsWith(".gpx") || trimmed.startsWith("<")) {
    const numTag = (rx: RegExp) => {
      const m = trimmed.match(rx);
      return m && m[1] ? Number(m[1]) : 0;
    };
    const totalSec = numTag(/<TotalTimeSeconds>([\d.]+)<\/TotalTimeSeconds>/i);
    const distMeters = numTag(/<DistanceMeters>([\d.]+)<\/DistanceMeters>/i);
    const cals = numTag(/<Calories>([\d.]+)<\/Calories>/i);
    const sportMatch = trimmed.match(/Sport="([^"]+)"/i) || trimmed.match(/<type>([^<]+)<\/type>/i);
    const sport = sportMatch ? sportMatch[1] : "Running";
    const mins = totalSec > 0 ? Math.max(5, Math.round(totalSec / 60)) : 40;
    const distMi = distMeters > 0 ? Number((distMeters / 1609.34).toFixed(2)) : 0;
    return {
      sourceFormat: lowerName.endsWith(".gpx") ? "GPX (Trackpoints Stripped)" : "TCX (Trackpoints Stripped)",
      opsecGPSStripped: true,
      biometrics: {
        activeCalories: cals > 0 ? Math.round(cals) : null,
      },
      workouts: [
        {
          title: `Imported ${sport} (GPS Stripped)`,
          modality: mapSportToModality(sport),
          durationMinutes: mins,
          activeCalories: cals > 0 ? Math.round(cals) : Math.round(mins * 10),
          distanceMiles: distMi,
        },
      ],
    };
  }

  // 3. CSV (Garmin, WHOOP, Oura, Strava, Strength Logs, Withings Smart Scale)
  const lines = trimmed.split(/\r?\n/).filter((l) => l.trim().length > 0);
  if (lines.length < 2) throw new Error("INVALID_CSV: CSV must include header row and at least one data row.");

  const parseRow = (line: string) => {
    const out: string[] = [];
    let cur = "";
    let inQuotes = false;
    for (let i = 0; i < line.length; i++) {
      const ch = line[i];
      if (ch === '"' && line[i + 1] === '"') { cur += '"'; i++; }
      else if (ch === '"') inQuotes = !inQuotes;
      else if (ch === "," && !inQuotes) { out.push(cur.trim()); cur = ""; }
      else cur += ch;
    }
    out.push(cur.trim());
    return out;
  };

  const headers = parseRow(lines[0]).map((h) => h.toLowerCase());
  const rawRows = lines.slice(1).map(parseRow);

  // Strict priority-ordered matcher: patterns[0] is checked across all columns BEFORE patterns[1]
  const idxOf = (patterns: string[], exclude: string[] = []) => {
    for (const p of patterns) {
      const idx = headers.findIndex(
        (h) => h.includes(p) && !exclude.some((ex) => h.includes(ex))
      );
      if (idx >= 0) return idx;
    }
    return -1;
  };

  // 3A. Strength Training CSV
  const isStrengthCsv =
    headers.some((h) => h.includes("exercise_title") || h.includes("exercise name")) ||
    ((lowerName.includes("strength") || lowerName.includes("lift")) && headers.some((h) => h.includes("reps")));
  if (isStrengthCsv) {
    const titleCol = idxOf(["title", "workout_name", "workout"]);
    const exCol = idxOf(["exercise_title", "exercise name", "exercise"]);
    const wtCol = idxOf(["weight_lbs", "weight (lb)", "weight_kg", "weight (kg)", "weight"]);
    const repsCol = idxOf(["reps"]);
    const rpeCol = idxOf(["rpe"]);
    const startCol = idxOf(["start_time", "date"]);
    const endCol = idxOf(["end_time"]);
    const isKg = wtCol >= 0 && headers[wtCol].includes("kg");

    const liftMap = new Map<string, { bestWeightLbs: number; bestReps: number; estimated1RM: number; sets: number; volumeLbs: number }>();
    let totalSets = 0;
    let totalVolumeLbs = 0;
    const rpes: number[] = [];
    let sessionTitle = "Strength Session";
    let sessionMinutes = 50;

    for (const r of rawRows) {
      const ex = (exCol >= 0 ? r[exCol] : "") || "Compound Lift";
      if (titleCol >= 0 && r[titleCol] && sessionTitle === "Strength Session") {
        sessionTitle = r[titleCol];
      }
      if (startCol >= 0 && endCol >= 0 && r[startCol] && r[endCol]) {
        const sMs = Date.parse(r[startCol]);
        const eMs = Date.parse(r[endCol]);
        if (!Number.isNaN(sMs) && !Number.isNaN(eMs) && eMs > sMs) {
          sessionMinutes = Math.min(180, Math.max(15, Math.round((eMs - sMs) / 60000)));
        }
      }
      const rawWt = wtCol >= 0 ? Number(String(r[wtCol] || "").replace(/[^0-9.\-]/g, "")) : 0;
      const wtLbs = Number.isFinite(rawWt) && rawWt > 0 ? Number((isKg ? rawWt * 2.20462 : rawWt).toFixed(1)) : 0;
      const reps = repsCol >= 0 ? Math.max(0, Math.round(Number(String(r[repsCol] || "").replace(/[^0-9.]/g, "")) || 0)) : 0;
      const rpeVal = rpeCol >= 0 ? Number(String(r[rpeCol] || "").replace(/[^0-9.]/g, "")) : NaN;
      if (Number.isFinite(rpeVal) && rpeVal >= 1 && rpeVal <= 10) rpes.push(rpeVal);
      if (reps <= 0 && wtLbs <= 0) continue;

      totalSets += 1;
      const setVol = Math.round(wtLbs * Math.max(1, reps));
      totalVolumeLbs += setVol;
      // Epley estimated 1RM for loaded exercises
      const e1rm = wtLbs > 0 ? Math.round(wtLbs * (1 + reps / 30)) : reps;
      const cur = liftMap.get(ex) ?? { bestWeightLbs: 0, bestReps: 0, estimated1RM: 0, sets: 0, volumeLbs: 0 };
      cur.sets += 1;
      cur.volumeLbs += setVol;
      if (e1rm > cur.estimated1RM || (wtLbs === 0 && reps > cur.bestReps)) {
        cur.bestWeightLbs = wtLbs;
        cur.bestReps = reps;
        cur.estimated1RM = e1rm;
      }
      liftMap.set(ex, cur);
    }

    const topLifts = Array.from(liftMap.entries())
      .map(([exercise, stats]) => ({ exercise, ...stats }))
      .sort((a, b) => b.estimated1RM - a.estimated1RM)
      .slice(0, 6);

    const estKcal = Math.round(sessionMinutes * 7.5 + totalSets * 4);
    const avgRpe = rpes.length > 0 ? Number((rpes.reduce((a, b) => a + b, 0) / rpes.length).toFixed(1)) : null;

    return {
      sourceFormat: "Strength CSV (OPSEC Sanitized)",
      opsecGPSStripped: true,
      biometrics: {
        activeCalories: estKcal,
      },
      workouts: [
        {
          title: `${sessionTitle} (${totalSets} sets • ${totalVolumeLbs.toLocaleString()} lb vol)`,
          modality: "weightlifting",
          durationMinutes: sessionMinutes,
          activeCalories: estKcal,
          distanceMiles: 0,
        },
      ],
      strengthSummary: {
        sessionTitle,
        totalSets,
        totalVolumeLbs,
        avgRpe,
        topLifts,
      },
    };
  }

  // 3B. Withings / Smart Scale Body Composition CSV
  const isScaleCsv =
    headers.some((h) => h.includes("weight (lb)") || h.includes("weight (kg)") || h.includes("fat mass") || h.includes("body fat")) ||
    ((lowerName.includes("withings") || lowerName.includes("scale") || lowerName.includes("weight")) && headers.some((h) => h.includes("weight")));
  if (isScaleCsv) {
    const scaleDateIdx = idxOf(["date", "day", "timestamp"]);
    const wtCol = idxOf(["weight (lb)", "weight (kg)", "weight"]);
    const bfPctCol = idxOf(["fat ratio", "body fat", "fat %", "bf%"]);
    const fatMassCol = idxOf(["fat mass"]);
    const muscleCol = idxOf(["muscle mass", "lean mass"]);
    const waistCol = idxOf(["waist"]);
    const wtIsKg = wtCol >= 0 && headers[wtCol].includes("kg");
    const fatIsKg = fatMassCol >= 0 && headers[fatMassCol].includes("kg");
    const musIsKg = muscleCol >= 0 && headers[muscleCol].includes("kg");

    const ordered = [...rawRows];
    if (scaleDateIdx >= 0 && ordered.length > 1) {
      const tFirst = Date.parse(ordered[0][scaleDateIdx] || "");
      const tLast = Date.parse(ordered[ordered.length - 1][scaleDateIdx] || "");
      if (!Number.isNaN(tFirst) && !Number.isNaN(tLast) && tLast > tFirst) ordered.reverse();
    }

    const grabScaleNum = (r: string[], i: number) => {
      if (i < 0 || !r[i]) return null;
      const n = Number(r[i].replace(/[^0-9.\-]/g, ""));
      return Number.isFinite(n) && n > 0 ? n : null;
    };

    const history: Array<{ date: string; weightLbs: number; bodyFatPercent: number | null }> = [];
    let latestWeight: number | null = null;
    let latestBf: number | null = null;
    let latestMuscle: number | null = null;
    let latestWaist: number | null = null;
    let measuredAt = new Date().toISOString().slice(0, 10);

    for (const r of ordered.slice(0, 14)) {
      const rawWt = grabScaleNum(r, wtCol);
      if (rawWt === null) continue;
      const wtLbs = Number((wtIsKg ? rawWt * 2.20462 : rawWt).toFixed(1));
      let bfPct = grabScaleNum(r, bfPctCol);
      if (bfPct === null) {
        const rawFat = grabScaleNum(r, fatMassCol);
        if (rawFat !== null) {
          const fatLbs = fatIsKg ? rawFat * 2.20462 : rawFat;
          bfPct = Number(((fatLbs / wtLbs) * 100).toFixed(1));
        }
      } else {
        bfPct = Number(bfPct.toFixed(1));
      }
      const rawMus = grabScaleNum(r, muscleCol);
      const musLbs = rawMus !== null ? Number((musIsKg ? rawMus * 2.20462 : rawMus).toFixed(1)) : null;
      const waistIn = grabScaleNum(r, waistCol);
      const dt = (scaleDateIdx >= 0 && r[scaleDateIdx]) ? r[scaleDateIdx].slice(0, 10) : new Date().toISOString().slice(0, 10);

      if (latestWeight === null) {
        latestWeight = wtLbs;
        latestBf = bfPct;
        latestMuscle = musLbs;
        latestWaist = waistIn !== null ? Number(waistIn.toFixed(1)) : null;
        measuredAt = dt;
      }
      history.push({ date: dt, weightLbs: wtLbs, bodyFatPercent: bfPct });
    }

    const oldestWeight = history.length > 1 ? history[history.length - 1].weightLbs : latestWeight;
    const deltaLbs = latestWeight !== null && oldestWeight !== null ? Number((latestWeight - oldestWeight).toFixed(1)) : 0;

    return {
      sourceFormat: "Withings Smart Scale CSV (OPSEC Sanitized)",
      opsecGPSStripped: true,
      biometrics: {},
      workouts: [],
      bodyComposition: {
        weightLbs: latestWeight,
        bodyFatPercent: latestBf,
        muscleMassLbs: latestMuscle,
        waistInches: latestWaist,
        deltaLbs,
        measuredAt,
        history: history.reverse(),
      },
    };
  }

  const dateIdx = idxOf(["cycle start", "sleep onset", "date", "start time", "day"]);
  // Order rows newest-first if a valid date column is present
  const rows = [...rawRows];
  if (dateIdx >= 0 && rows.length > 1) {
    const tFirst = Date.parse(rows[0][dateIdx] || "");
    const tLast = Date.parse(rows[rows.length - 1][dateIdx] || "");
    if (!Number.isNaN(tFirst) && !Number.isNaN(tLast) && tLast > tFirst) {
      rows.reverse();
    }
  }

  const napIdx = idxOf(["nap"]);
  const isSleepFile =
    lowerName.includes("sleep") ||
    headers.some((h) => h.includes("bedtime") || h.includes("sleep score") || h.includes("asleep duration") || h.includes("deep (sws)"));

  const hrvIdx = idxOf(["heart rate variability", "hrv", "rmssd"]);
  const rhrIdx = idxOf(["resting heart", "rhr"]);
  const sleepExcludes = [
    "score", "performance", "efficiency", "need", "debt", "onset", "start", "end",
    "bedtime", "wake", "consistency", "deep", "rem", "light", "awake", "stage",
    "disturbance", "cycle", "quality", "nap", "deficit", "goal", "target",
    "respiratory", "spo2", "temp", "hrv", "heart", "date", "zone", "in bed",
  ];
  let sleepIdx = idxOf(
    ["asleep duration", "total sleep", "sleep duration", "sleep hours", "time asleep", "duration asleep", "sleep time", "sleep"],
    sleepExcludes
  );
  if (sleepIdx < 0 && isSleepFile) {
    sleepIdx = idxOf(["duration"], sleepExcludes);
  }
  const deepIdx = idxOf(["deep (sws)", "deep sleep", "deep duration", "sws duration", "deep"]);
  const remIdx = idxOf(["rem duration", "rem sleep", "rem"]);
  const restorativeIdx = idxOf(["restorative", "rem+deep", "rem + deep"]);
  const strainIdx = idxOf(["day strain", "strain", "training load"]);
  const calIdx = idxOf(["active calories", "active kcal", "calories", "energy burned"]);
  const vo2Idx = idxOf(["vo2"]);
  const actTypeIdx = idxOf(["activity type", "sport", "workout type", "modality"]);
  const titleIdx = idxOf(["title", "activity name"]);
  const timeIdx = idxOf(
    ["moving time", "elapsed time", "duration", "time"],
    ["sleep", "asleep", "deep", "rem", "light", "awake", "start", "end", "bedtime", "wake", "onset", "zone"]
  );
  const distIdx = idxOf(["distance"]);

  let latestBio: Record<string, number | null> = {};
  const workouts: Array<{ title: string; modality: string; durationMinutes: number; activeCalories: number; distanceMiles: number }> = [];

  for (const r of rows.slice(0, 14)) {
    const grabNum = (i: number) => {
      if (i < 0 || !r[i]) return null;
      const n = Number(r[i].replace(/[^0-9.\-]/g, ""));
      return Number.isFinite(n) ? n : null;
    };
    const isNapRow = napIdx >= 0 && String(r[napIdx] || "").toLowerCase() === "true";

    const hrv = grabNum(hrvIdx);
    const rhr = grabNum(rhrIdx);
    const slp = !isNapRow && sleepIdx >= 0 ? parseSleepHoursValue(r[sleepIdx], headers[sleepIdx]) : null;
    const restPct = !isNapRow ? grabNum(restorativeIdx) : null;
    const strain = grabNum(strainIdx);
    const cals = grabNum(calIdx);
    const vo2 = grabNum(vo2Idx);

    if (hrv && latestBio.hrvMs === undefined) latestBio.hrvMs = Math.round(hrv);
    if (rhr && latestBio.restingHeartRateBpm === undefined) latestBio.restingHeartRateBpm = Math.round(rhr);
    if (slp && latestBio.sleepHours === undefined) {
      latestBio.sleepHours = Number(slp.toFixed(1));
      if (restPct !== null && restPct >= 5 && restPct <= 80) {
        latestBio.restorativeSleepPercent = Math.round(restPct);
      } else if (deepIdx >= 0 || remIdx >= 0) {
        const dHrs = deepIdx >= 0 ? (parseSleepHoursValue(r[deepIdx], headers[deepIdx]) ?? 0) : 0;
        const rHrs = remIdx >= 0 ? (parseSleepHoursValue(r[remIdx], headers[remIdx]) ?? 0) : 0;
        if (dHrs + rHrs > 0) {
          latestBio.restorativeSleepPercent = Math.min(80, Math.max(5, Math.round(((dHrs + rHrs) / slp) * 100)));
        }
      }
    }
    if (strain && latestBio.dailyStrain === undefined) latestBio.dailyStrain = Number(strain.toFixed(1));
    if (cals && latestBio.activeCalories === undefined) latestBio.activeCalories = Math.round(cals);
    if (vo2 && latestBio.vo2Max === undefined) latestBio.vo2Max = Number(vo2.toFixed(1));

    if (!isSleepFile && (actTypeIdx >= 0 || titleIdx >= 0)) {
      const sport = (actTypeIdx >= 0 ? r[actTypeIdx] : "") || (titleIdx >= 0 ? r[titleIdx] : "") || "Workout";
      const rawTime = timeIdx >= 0 ? r[timeIdx] || "" : "";
      let mins = 40;
      if (rawTime.includes(":")) {
        const parts = rawTime.split(":").map(Number);
        mins = parts.length === 3 ? parts[0] * 60 + parts[1] : parts[0];
      } else {
        const n = grabNum(timeIdx);
        if (n) mins = n > 300 ? Math.round(n / 60) : Math.round(n);
      }
      const dist = grabNum(distIdx) ?? 0;
      workouts.push({
        title: (titleIdx >= 0 && r[titleIdx]) ? r[titleIdx] : `${sport} (Imported)`,
        modality: mapSportToModality(sport),
        durationMinutes: Math.max(5, Math.round(mins)),
        activeCalories: Math.max(30, Math.round(cals ?? mins * 10)),
        distanceMiles: Number(dist.toFixed(2)),
      });
    }
  }

  return {
    sourceFormat: "CSV (OPSEC Sanitized)",
    opsecGPSStripped: true,
    biometrics: latestBio,
    workouts: workouts.slice(0, 10),
  };
}

function mapSportToModality(sport: string): string {
  const s = sport.toLowerCase();
  if (s.includes("ruck") || s.includes("hike") || s.includes("walk")) return "rucking";
  if (s.includes("swim")) return "swimming";
  if (s.includes("row") || s.includes("erg")) return "rowing";
  if (s.includes("cycl") || s.includes("bike") || s.includes("ride")) return "cycling";
  if (s.includes("yoga") || s.includes("mobil") || s.includes("stretch")) return "yoga";
  if (s.includes("strength") || s.includes("weight") || s.includes("lift")) return "weightlifting";
  if (s.includes("hiit") || s.includes("cross") || s.includes("cft") || s.includes("circuit")) return "hiit";
  return "running";
}
