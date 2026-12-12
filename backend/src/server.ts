import http from "node:http";
import { URL } from "node:url";
import {
  WEARABLE_PROVIDERS,
  buildOAuthAuthorizeRequest,
  normalizeWearablePayload,
  exchangeOAuthCode,
  fetchLiveProviderTelemetry,
  parseWearableExportFile,
  type ProviderSlug,
} from "./providers/registry.ts";
import { evaluateReadiness, evaluateUSMCBCP, aggregateRolling7DayActivity, synthesizeIndividualizedPlan, buildPeriodizedBlock, getServiceFitnessStandards, type ServiceBranch } from "./analytics/readiness.ts";
import { parseNutritionLabelText, analyzePlatedMealPhoto } from "./nutrition/scanner.ts";
import { dispatchAutomatedExport, type ExportScheduleConfig, type MacroExportPayload } from "./nutrition/exporter.ts";
import { parseVoiceOrTextCheckIn } from "./intelligence/checkin.ts";
import { synthesizeLongitudinalMemory } from "./intelligence/memory.ts";

const PORT = Number(process.env.PORT ?? 8787);
const PUBLIC_BASE_URL = process.env.PUBLIC_BASE_URL ?? `http://localhost:${PORT}`;

function sendJson(res: http.ServerResponse, status: number, body: unknown) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "X-OPSEC-GPS-Policy": "stripped",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization, X-OPSEC-Strip-GPS",
  });
  res.end(JSON.stringify(body, null, 2));
}

async function readJsonBody(req: http.IncomingMessage): Promise<Record<string, unknown>> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) {
    chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk));
  }
  if (chunks.length === 0) return {};
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf-8")) as Record<string, unknown>;
  } catch {
    return {};
  }
}

export function createServer() {
  return http.createServer(async (req, res) => {
    const url = new URL(req.url ?? "/", PUBLIC_BASE_URL);
    const path = url.pathname;

    if (req.method === "OPTIONS") {
      res.writeHead(204, {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization, X-OPSEC-Strip-GPS",
      });
      return res.end();
    }

    if (req.method === "GET" && path === "/health") {
      return sendJson(res, 200, {
        service: "sentinel-wearable-connector",
        fullName: "SENTINEL — Sleep, Endurance, Nutrition, and Training Intelligence Network for Enhanced Longevity",
        status: "ok",
        advisoryOnly: true,
        notMedicalAdvice: true,
        opsecPolicy: "gps_stripped_by_default",
        servicesSupported: ["usmc", "army", "navy", "airForce", "spaceForce", "coastGuard"],
        providers: Object.keys(WEARABLE_PROVIDERS),
      });
    }

    if (req.method === "GET" && path === "/api/v1/standards") {
      const branch = (url.searchParams.get("branch") ?? "usmc") as ServiceBranch;
      const age = Number(url.searchParams.get("age") ?? 25);
      const sex = url.searchParams.get("sex") === "female" ? "female" : "male";
      return sendJson(res, 200, getServiceFitnessStandards(branch, age, sex));
    }

    // List supported COTS wearables and their OPSEC transport profiles
    if (req.method === "GET" && path === "/api/v1/wearables") {
      return sendJson(res, 200, {
        providers: Object.values(WEARABLE_PROVIDERS),
      });
    }

    // Step 1 of OAuth2 PKCE flow: return provider authorize URL for iOS ASWebAuthenticationSession
    const authMatch = path.match(/^\/api\/v1\/oauth\/([a-z]+)\/authorize$/);
    if (req.method === "GET" && authMatch) {
      const slug = authMatch[1] as ProviderSlug;
      if (!(slug in WEARABLE_PROVIDERS)) {
        return sendJson(res, 404, { error: `Unknown wearable provider: ${slug}` });
      }
      return sendJson(res, 200, buildOAuthAuthorizeRequest(slug, PUBLIC_BASE_URL));
    }

    // Step 2 of OAuth2 PKCE flow: exchange authorization code for access token
    const cbMatch = path.match(/^\/api\/v1\/oauth\/([a-z]+)\/callback$/);
    if (req.method === "GET" && cbMatch) {
      const slug = cbMatch[1] as ProviderSlug;
      if (!(slug in WEARABLE_PROVIDERS)) {
        return sendJson(res, 404, { error: `Unknown wearable provider: ${slug}` });
      }
      const code = url.searchParams.get("code") ?? "";
      const codeVerifier = url.searchParams.get("code_verifier") ?? undefined;
      try {
        const tokenRes = await exchangeOAuthCode({ slug, code, codeVerifier, baseUrl: PUBLIC_BASE_URL });
        return sendJson(res, 200, tokenRes);
      } catch (err: any) {
        return sendJson(res, 502, { error: err?.message ?? "OAuth token exchange error" });
      }
    }

    // Live API fetch from Oura v2, Strava v3, or WHOOP v1 using user token (GPS stripped)
    const liveMatch = path.match(/^\/api\/v1\/wearables\/([a-z]+)\/live-fetch$/);
    if (req.method === "POST" && liveMatch) {
      const slug = liveMatch[1] as ProviderSlug;
      if (!(slug in WEARABLE_PROVIDERS)) {
        return sendJson(res, 404, { error: `Unknown wearable provider: ${slug}` });
      }
      const body = await readJsonBody(req) as any;
      try {
        const telemetry = await fetchLiveProviderTelemetry(slug, String(body.accessToken ?? ""));
        return sendJson(res, 200, telemetry);
      } catch (err: any) {
        return sendJson(res, 400, { error: err?.message ?? "Live provider sync failed" });
      }
    }

    // Parse uploaded Garmin/WHOOP/Strava/Apple Health CSV, JSON, TCX, or GPX export (GPS stripped)
    if (req.method === "POST" && path === "/api/v1/wearables/import-file") {
      const body = await readJsonBody(req) as any;
      try {
        const parsed = parseWearableExportFile(String(body.content ?? ""), String(body.filename ?? "export.csv"));
        return sendJson(res, 200, parsed);
      } catch (err: any) {
        return sendJson(res, 400, { error: err?.message ?? "Could not parse wearable export file" });
      }
    }

    // Sync & normalize wearable payload while guaranteeing GPS/location stripping
    const syncMatch = path.match(/^\/api\/v1\/wearables\/([a-z]+)\/sync$/);
    if (req.method === "POST" && syncMatch) {
      const slug = syncMatch[1] as ProviderSlug;
      if (!(slug in WEARABLE_PROVIDERS)) {
        return sendJson(res, 404, { error: `Unknown wearable provider: ${slug}` });
      }
      const rawBody = await readJsonBody(req);
      const normalized = normalizeWearablePayload(slug, rawBody);
      return sendJson(res, 200, normalized);
    }

    // Automated Macro & Readiness Export (CSV / JSON / HTTPS Webhook)
    if (req.method === "POST" && path === "/api/v1/exports/macros") {
      const body = await readJsonBody(req) as any;
      const config: ExportScheduleConfig = {
        enabled: body.config?.enabled !== false,
        frequency: body.config?.frequency ?? "daily",
        format: body.config?.format === "json" ? "json" : "csv",
        scheduledHourLocal: Number(body.config?.scheduledHourLocal ?? 21),
        webhookUrl: body.config?.webhookUrl ? String(body.config.webhookUrl) : undefined,
        lastExportedAtISO: body.config?.lastExportedAtISO ?? null,
      };
      const payload = body.payload as MacroExportPayload;
      try {
        const result = await dispatchAutomatedExport(config, payload);
        return sendJson(res, 200, result);
      } catch (err: any) {
        return sendJson(res, 400, { error: err?.message ?? "Export dispatch failed" });
      }
    }

    // Evaluate Readiness
    if (req.method === "POST" && path === "/api/v1/analytics/readiness") {
      const body = await readJsonBody(req) as any;
      const readiness = evaluateReadiness({
        hrvMs: Number(body.hrvMs ?? 72),
        baselineHrvMs: Number(body.baselineHrvMs ?? 68),
        restingHeartRateBpm: Number(body.restingHeartRateBpm ?? 51),
        baselineRhrBpm: Number(body.baselineRhrBpm ?? 52),
        sleepHours: Number(body.sleepHours ?? 7.5),
        restorativeSleepPercent: Number(body.restorativeSleepPercent ?? 40),
        acuteStrain: Number(body.acuteStrain ?? 14.0),
        chronicStrain: Number(body.chronicStrain ?? 12.2),
      });
      return sendJson(res, 200, readiness);
    }

    if (req.method === "POST" && path === "/api/v1/usmc/bcp") {
      const body = await readJsonBody(req) as any;
      const result = evaluateUSMCBCP({
        age: Number(body.age ?? 25),
        sex: body.sex === "female" ? "female" : "male",
        heightInches: Number(body.heightInches ?? 70),
        weightLbs: Number(body.weightLbs ?? 185),
        bodyFatPercent: body.bodyFatPercent !== undefined ? Number(body.bodyFatPercent) : undefined,
        pftScore: Number(body.pftScore ?? 275),
        cftScore: Number(body.cftScore ?? 280),
      });
      return sendJson(res, 200, result);
    }

    if (req.method === "POST" && path === "/api/v1/analytics/activity-7d") {
      const body = await readJsonBody(req) as any;
      const sessions = Array.isArray(body.sessions) ? body.sessions : [];
      const refDate = body.referenceDateISO ? new Date(String(body.referenceDateISO)) : new Date();
      return sendJson(res, 200, aggregateRolling7DayActivity(sessions, refDate));
    }

    if (req.method === "POST" && path === "/api/v1/plans/generate") {
      const body = await readJsonBody(req) as any;
      return sendJson(
        res,
        200,
        synthesizeIndividualizedPlan({
          serviceBranch: body.serviceBranch ?? "usmc",
          goal: String(body.goal ?? "ultra50K"),
          customGoalTitle: body.customGoalTitle ? String(body.customGoalTitle) : undefined,
          maxSessionMinutes: Number(body.maxSessionMinutes ?? 60),
          allowWeekendLongSession: body.allowWeekendLongSession !== false,
          restDaysPerWeek: Number(body.restDaysPerWeek ?? 1),
          includeFullMobilityDay: body.includeFullMobilityDay !== false,
          readinessScore: Number(body.readinessScore ?? 82),
          currentPftScore: body.currentPftScore !== undefined ? Number(body.currentPftScore) : undefined,
          targetPftScore: body.targetPftScore !== undefined ? Number(body.targetPftScore) : undefined,
          currentCftScore: body.currentCftScore !== undefined ? Number(body.currentCftScore) : undefined,
          targetCftScore: body.targetCftScore !== undefined ? Number(body.targetCftScore) : undefined,
          targetDateISO: body.targetDateISO ? String(body.targetDateISO) : undefined,
          referenceDateISO: body.referenceDateISO ? String(body.referenceDateISO) : undefined,
          totalWeeks: body.totalWeeks !== undefined ? Number(body.totalWeeks) : undefined,
          activeWeek: body.activeWeek !== undefined ? Number(body.activeWeek) : undefined,
        })
      );
    }

    if (req.method === "POST" && path === "/api/v1/plans/periodized") {
      const body = await readJsonBody(req) as any;
      return sendJson(
        res,
        200,
        buildPeriodizedBlock({
          serviceBranch: body.serviceBranch ?? "usmc",
          goal: String(body.goal ?? "pftPeak"),
          maxSessionMinutes: Number(body.maxSessionMinutes ?? 60),
          allowWeekendLongSession: body.allowWeekendLongSession !== false,
          restDaysPerWeek: Number(body.restDaysPerWeek ?? 1),
          includeFullMobilityDay: body.includeFullMobilityDay !== false,
          readinessScore: Number(body.readinessScore ?? 82),
          targetDateISO: body.targetDateISO ? String(body.targetDateISO) : undefined,
          referenceDateISO: body.referenceDateISO ? String(body.referenceDateISO) : undefined,
          totalWeeks: body.totalWeeks !== undefined ? Number(body.totalWeeks) : undefined,
          activeWeek: body.activeWeek !== undefined ? Number(body.activeWeek) : undefined,
        })
      );
    }

    // Conversational & Voice-First Quick Check-In (100% OPSEC-safe deterministic NLP)
    if (req.method === "POST" && path === "/api/v1/checkin/parse") {
      const body = await readJsonBody(req) as any;
      const result = parseVoiceOrTextCheckIn(String(body.text ?? ""), {
        readinessScore: body.readinessScore !== undefined ? Number(body.readinessScore) : undefined,
        sleepHours: body.sleepHours !== undefined ? Number(body.sleepHours) : undefined,
        recentSorenessRegions: Array.isArray(body.recentSorenessRegions) ? body.recentSorenessRegions.map(String) : [],
        serviceBranch: body.serviceBranch ? String(body.serviceBranch) : undefined,
      });
      return sendJson(res, 200, result);
    }

    // Longitudinal Brain Memory Synthesis (30d / 90d trends & recurring pattern detection)
    if (req.method === "POST" && path === "/api/v1/analytics/memory-synthesis") {
      const body = await readJsonBody(req) as any;
      const entries = Array.isArray(body.entries) ? body.entries : [];
      const refDate = body.referenceDateISO ? new Date(String(body.referenceDateISO)) : new Date();
      return sendJson(res, 200, synthesizeLongitudinalMemory(entries, refDate));
    }

    if (req.method === "POST" && path === "/api/v1/nutrition/parse-label") {
      const body = await readJsonBody(req) as any;
      const parsed = parseNutritionLabelText(String(body.ocrText ?? ""));
      if (!parsed) {
        return sendJson(res, 422, { error: "Could not detect nutrition facts fields from OCR text." });
      }
      return sendJson(res, 200, parsed);
    }

    if (req.method === "POST" && path === "/api/v1/nutrition/analyze-photo") {
      const body = await readJsonBody(req) as any;
      try {
        const result = await analyzePlatedMealPhoto({
          imageBase64: body.imageBase64 ? String(body.imageBase64) : undefined,
          mealHint: body.mealHint ? String(body.mealHint) : "",
          opsecExifStripped: body.opsecExifStripped === true,
        });
        return sendJson(res, 200, result);
      } catch (err: any) {
        return sendJson(res, 400, { error: err?.message ?? "OPSEC EXIF check failed" });
      }
    }

    return sendJson(res, 404, { error: "Endpoint not found" });
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const server = createServer();
  server.listen(PORT, () => {
    console.log(`SENTINEL OAuth2 Wearable & Export Connector listening on ${PUBLIC_BASE_URL}`);
  });
}
