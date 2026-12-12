import { stripSensitiveLocationData } from "../opsec/sanitizer.ts";

export type ExportFrequency = "manual" | "onMeal" | "daily" | "weekly" | "rolling7d";
export type ExportFormat = "csv" | "json";

export interface MacroMealRecord {
  dateISO?: string;
  name: string;
  category?: string;
  calories: number;
  proteinGrams: number;
  carbsGrams: number;
  fatGrams: number;
}

export interface MacroExportPayload {
  serviceBranch: string;
  callsign?: string;
  exportedAtISO?: string;
  targets: {
    calories: number;
    proteinGrams: number;
    carbsGrams: number;
    fatGrams: number;
    hydrationOz: number;
    sodiumMg: number;
  };
  hydrationLoggedOz: number;
  readiness?: {
    score: number;
    hrvMs: number;
    restingHeartRateBpm: number;
    sleepHours: number;
    dailyStrain: number;
  };
  meals: MacroMealRecord[];
}

export interface ExportScheduleConfig {
  enabled: boolean;
  frequency: ExportFrequency;
  format: ExportFormat;
  scheduledHourLocal: number; // 0..23 (e.g. 21 for 2100 LCL)
  webhookUrl?: string;
  lastExportedAtISO?: string | null;
}

function csvEscape(val: string | number | undefined | null): string {
  const s = String(val ?? "");
  if (/[",\n\r]/.test(s)) {
    return `"${s.replace(/"/g, '""')}"`;
  }
  return s;
}

export function buildMacroExportCSV(payload: MacroExportPayload): string {
  const safe = stripSensitiveLocationData(payload);
  const exportedAt = safe.exportedAtISO || new Date().toISOString();
  const dateDay = exportedAt.slice(0, 10);

  const header = [
    "date",
    "service_branch",
    "meal_name",
    "category",
    "calories",
    "protein_g",
    "carbs_g",
    "fat_g",
    "target_calories",
    "target_protein_g",
    "target_carbs_g",
    "target_fat_g",
    "hydration_oz",
    "target_hydration_oz",
    "readiness_score",
    "hrv_ms",
    "sleep_hrs",
    "daily_strain",
  ].join(",");

  const meals = Array.isArray(safe.meals) && safe.meals.length > 0
    ? safe.meals
    : [{ name: "Daily Summary (No Meals Logged)", category: "Summary", calories: 0, proteinGrams: 0, carbsGrams: 0, fatGrams: 0 }];

  const rows = meals.map((m) =>
    [
      csvEscape((m.dateISO || dateDay).slice(0, 10)),
      csvEscape(safe.serviceBranch || "usmc"),
      csvEscape(m.name),
      csvEscape(m.category || "Meal"),
      csvEscape(m.calories),
      csvEscape(m.proteinGrams),
      csvEscape(m.carbsGrams),
      csvEscape(m.fatGrams),
      csvEscape(safe.targets.calories),
      csvEscape(safe.targets.proteinGrams),
      csvEscape(safe.targets.carbsGrams),
      csvEscape(safe.targets.fatGrams),
      csvEscape(safe.hydrationLoggedOz),
      csvEscape(safe.targets.hydrationOz),
      csvEscape(safe.readiness?.score ?? ""),
      csvEscape(safe.readiness?.hrvMs ?? ""),
      csvEscape(safe.readiness?.sleepHours ?? ""),
      csvEscape(safe.readiness?.dailyStrain ?? ""),
    ].join(",")
  );

  // Append totals row for instant spreadsheet readability
  const totals = meals.reduce(
    (acc, m) => ({
      kcal: acc.kcal + (Number(m.calories) || 0),
      p: acc.p + (Number(m.proteinGrams) || 0),
      c: acc.c + (Number(m.carbsGrams) || 0),
      f: acc.f + (Number(m.fatGrams) || 0),
    }),
    { kcal: 0, p: 0, c: 0, f: 0 }
  );

  rows.push(
    [
      csvEscape(dateDay),
      csvEscape(safe.serviceBranch || "usmc"),
      csvEscape("DAILY TOTAL"),
      csvEscape("Summary"),
      csvEscape(totals.kcal),
      csvEscape(totals.p),
      csvEscape(totals.c),
      csvEscape(totals.f),
      csvEscape(safe.targets.calories),
      csvEscape(safe.targets.proteinGrams),
      csvEscape(safe.targets.carbsGrams),
      csvEscape(safe.targets.fatGrams),
      csvEscape(safe.hydrationLoggedOz),
      csvEscape(safe.targets.hydrationOz),
      csvEscape(safe.readiness?.score ?? ""),
      csvEscape(safe.readiness?.hrvMs ?? ""),
      csvEscape(safe.readiness?.sleepHours ?? ""),
      csvEscape(safe.readiness?.dailyStrain ?? ""),
    ].join(",")
  );

  return [header, ...rows].join("\n");
}

export function buildMacroExportJSON(payload: MacroExportPayload) {
  const safe = stripSensitiveLocationData(payload);
  const meals = Array.isArray(safe.meals) ? safe.meals : [];
  const totals = meals.reduce(
    (acc, m) => ({
      calories: acc.calories + (Number(m.calories) || 0),
      proteinGrams: acc.proteinGrams + (Number(m.proteinGrams) || 0),
      carbsGrams: acc.carbsGrams + (Number(m.carbsGrams) || 0),
      fatGrams: acc.fatGrams + (Number(m.fatGrams) || 0),
    }),
    { calories: 0, proteinGrams: 0, carbsGrams: 0, fatGrams: 0 }
  );

  return {
    app: "SENTINEL",
    advisoryOnly: true,
    notMedicalAdvice: true,
    opsecGPSStripped: true,
    exportedAtISO: safe.exportedAtISO || new Date().toISOString(),
    serviceBranch: safe.serviceBranch || "usmc",
    totals,
    targets: safe.targets,
    hydrationLoggedOz: safe.hydrationLoggedOz,
    readiness: safe.readiness ?? null,
    meals,
  };
}

export function computeNextExportISO(config: ExportScheduleConfig, fromDate: Date = new Date()): string | null {
  if (!config.enabled || config.frequency === "manual") return null;
  if (config.frequency === "onMeal") return fromDate.toISOString();

  const next = new Date(fromDate);
  const hour = Math.min(23, Math.max(0, Math.round(config.scheduledHourLocal ?? 21)));
  next.setMinutes(0, 0, 0);

  if (config.frequency === "daily") {
    next.setHours(hour);
    if (next <= fromDate) next.setDate(next.getDate() + 1);
    return next.toISOString();
  }
  if (config.frequency === "weekly" || config.frequency === "rolling7d") {
    next.setDate(next.getDate() + 7);
    next.setHours(hour);
    return next.toISOString();
  }
  return null;
}

export function isExportDue(config: ExportScheduleConfig, now: Date = new Date()): boolean {
  if (!config.enabled || config.frequency === "manual") return false;
  if (config.frequency === "onMeal") return true;
  if (!config.lastExportedAtISO) return true;

  const last = new Date(config.lastExportedAtISO);
  if (Number.isNaN(last.getTime())) return true;
  const elapsedHours = (now.getTime() - last.getTime()) / (1000 * 60 * 60);

  if (config.frequency === "daily") return elapsedHours >= 24;
  if (config.frequency === "weekly" || config.frequency === "rolling7d") return elapsedHours >= 24 * 7;
  return false;
}

export async function dispatchAutomatedExport(
  config: ExportScheduleConfig,
  payload: MacroExportPayload
) {
  const format: ExportFormat = config.format === "json" ? "json" : "csv";
  const csv = buildMacroExportCSV(payload);
  const jsonBody = buildMacroExportJSON(payload);
  const exportedAtISO = new Date().toISOString();
  const nextScheduledExportISO = computeNextExportISO(config, new Date(exportedAtISO));

  let webhookDelivered = false;
  let webhookStatus: number | null = null;
  let webhookMessage = "Export package generated locally (no webhook URL configured).";

  if (config.webhookUrl && config.webhookUrl.trim()) {
    let parsedUrl: URL;
    try {
      parsedUrl = new URL(config.webhookUrl.trim());
    } catch {
      throw new Error("INVALID_WEBHOOK_URL: Provide a valid https:// webhook URL.");
    }
    if (parsedUrl.protocol !== "https:") {
      throw new Error("OPSEC_WEBHOOK_POLICY: Automated export webhooks must use HTTPS.");
    }
    const res = await fetch(parsedUrl.toString(), {
      method: "POST",
      headers: {
        "Content-Type": format === "csv" ? "text/csv; charset=utf-8" : "application/json; charset=utf-8",
        "X-SENTINEL-Export-Frequency": config.frequency,
        "X-SENTINEL-OPSEC-GPS": "stripped",
      },
      body: format === "csv" ? csv : JSON.stringify(jsonBody),
    });
    webhookDelivered = res.ok;
    webhookStatus = res.status;
    webhookMessage = res.ok
      ? `Automated ${format.toUpperCase()} export delivered to webhook (HTTP ${res.status}).`
      : `Webhook returned HTTP ${res.status}.`;
  }

  return {
    exportedAtISO,
    frequency: config.frequency,
    format,
    nextScheduledExportISO,
    webhookDelivered,
    webhookStatus,
    webhookMessage,
    csv,
    json: jsonBody,
  };
}
