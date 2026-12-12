/**
 * SENTINEL Conversational & Voice-First Quick Check-In Engine (100% On-Device / OPSEC-Safe)
 * Parses natural-language voice transcripts or text check-ins into structured workouts,
 * meals, hydration, subjective RPE/soreness/sleep telemetry, and tactical coaching guidance.
 */

export interface QuickCheckInContext {
  readinessScore?: number;
  sleepHours?: number;
  recentSorenessRegions?: string[];
  serviceBranch?: string;
}

export interface ParsedWorkoutLog {
  title: string;
  modality: "running" | "rucking" | "weightlifting" | "swimming" | "rowing" | "cycling" | "yoga" | "hiit";
  durationMinutes: number;
  distanceMiles: number;
  packWeightLbs: number | null;
  rpe: number | null;
  activeCalories: number;
}

export interface ParsedMealLog {
  name: string;
  category: string;
  calories: number;
  proteinGrams: number;
  carbsGrams: number;
  fatGrams: number;
}

export interface QuickCheckInResult {
  sanitizedText: string;
  opsecRedactedCount: number;
  detectedIntents: Array<"workout" | "meal" | "hydration" | "sleep" | "soreness" | "note">;
  workout: ParsedWorkoutLog | null;
  meal: ParsedMealLog | null;
  hydrationOz: number | null;
  sleepHours: number | null;
  rpe: number | null;
  sorenessRegions: string[];
  fatigueFlags: string[];
  memoryTags: string[];
  recommendedGuardrail: "none" | "lowerLimbProtect" | "shoulderFriendly";
  coachReply: string;
}

const OPSEC_TEXT_PATTERNS: Array<{ rx: RegExp; replacement: string }> = [
  // Lat/Lng coordinates e.g. 33.3046, -117.3506
  { rx: /\b-?\d{1,2}\.\d{3,8}\s*,\s*-?\d{1,3}\.\d{3,8}\b/g, replacement: "[GPS_REDACTED]" },
  // MGRS grid coordinates e.g. 11S MS 67234 86123 or 18SUJ2348006479
  { rx: /\b\d{1,2}[C-HJ-NP-X]\s*[A-HJ-NP-Z]{2}\s*\d{4,10}(?:\s*\d{2,5})?\b/gi, replacement: "[GRID_REDACTED]" },
  // Unit UIC / DODID patterns
  { rx: /\b(?:uic|dodid)\s*[:#-]?\s*[a-z0-9]{5,10}\b/gi, replacement: "[UNIT_ID_REDACTED]" },
];

export function sanitizeCheckInText(rawText: string): { text: string; redactedCount: number } {
  let text = String(rawText ?? "").trim();
  let redactedCount = 0;
  for (const { rx, replacement } of OPSEC_TEXT_PATTERNS) {
    text = text.replace(rx, () => {
      redactedCount += 1;
      return replacement;
    });
  }
  return { text, redactedCount };
}

const MEAL_PRESETS: Array<{ keywords: string[]; meal: ParsedMealLog }> = [
  {
    keywords: ["chicken", "rice"],
    meal: { name: "Chicken & Rice Bowl", category: "Lunch / Chow", calories: 640, proteinGrams: 52, carbsGrams: 70, fatGrams: 14 },
  },
  {
    keywords: ["mre", "ration"],
    meal: { name: "Field MRE Ration", category: "Field Ration", calories: 1250, proteinGrams: 44, carbsGrams: 165, fatGrams: 45 },
  },
  {
    keywords: ["protein shake", "whey", "fairlife", "core power"],
    meal: { name: "Protein Recovery Shake", category: "Post-Workout", calories: 240, proteinGrams: 42, carbsGrams: 10, fatGrams: 4 },
  },
  {
    keywords: ["omelet", "eggs", "oatmeal"],
    meal: { name: "Eggs & Oatmeal Breakfast", category: "Breakfast", calories: 620, proteinGrams: 38, carbsGrams: 58, fatGrams: 24 },
  },
  {
    keywords: ["salmon", "sweet potato", "fish"],
    meal: { name: "Salmon & Sweet Potato Plate", category: "Dinner", calories: 610, proteinGrams: 46, carbsGrams: 48, fatGrams: 24 },
  },
  {
    keywords: ["steak", "beef", "burger"],
    meal: { name: "Steak / Beef Recovery Plate", category: "Dinner", calories: 720, proteinGrams: 56, carbsGrams: 45, fatGrams: 32 },
  },
  {
    keywords: ["protein bar", "quest", "clif"],
    meal: { name: "Tactical Protein / Energy Bar", category: "Snack", calories: 220, proteinGrams: 20, carbsGrams: 24, fatGrams: 7 },
  },
];

function detectModality(lower: string): ParsedWorkoutLog["modality"] | null {
  if (/\b(ruck|rucked|rucking|pack hike|hump|weighted hike)\b/.test(lower)) return "rucking";
  if (/\b(run|ran|running|jog|jogged|tempo|intervals|track|pft run|trail run|5k|10k|mile run)\b/.test(lower)) return "running";
  if (/\b(lift|lifted|lifting|deadlift|squat|bench|pull-?ups?|strength|gym|weights|press)\b/.test(lower)) return "weightlifting";
  if (/\b(swim|swam|swimming|pool|laps|css)\b/.test(lower)) return "swimming";
  if (/\b(row|rowed|rowing|erg|concept2)\b/.test(lower)) return "rowing";
  if (/\b(bike|biked|cycling|ride|rode|zwift|peloton|spin)\b/.test(lower)) return "cycling";
  if (/\b(yoga|mobility|stretch|stretching|foam roll|recovery flow)\b/.test(lower)) return "yoga";
  if (/\b(hiit|cft|crossfit|circuit|wod|metcon|burpees|ammo can|maneuver under fire)\b/.test(lower)) return "hiit";
  return null;
}

function extractDurationMinutes(lower: string): number | null {
  // "1h 25m" or "1 hr 20 min"
  const hm = lower.match(/\b(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hour|hours)\s*(\d+)\s*(?:m|min|mins|minutes)\b/);
  if (hm) return Math.round(Number(hm[1]) * 60 + Number(hm[2]));

  // "45 min", "45m", "45 minutes"
  const mins = lower.match(/\b(\d{1,3})\s*(?:min|mins|minutes|m)\b/);
  if (mins) {
    const v = Number(mins[1]);
    if (v >= 5 && v <= 420) return v;
  }

  // "easy 45 on zwift" / "did 30 on the erg"
  const implicit = lower.match(/\b(?:easy|hard|tempo|zone\s*2|steady|recovery|did)\s+(\d{2,3})\b/);
  if (implicit) {
    const v = Number(implicit[1]);
    if (v >= 10 && v <= 240) return v;
  }

  return null;
}

function extractDistanceMiles(lower: string): number {
  const mi = lower.match(/\b(\d+(?:\.\d+)?)\s*(?:mi|mile|miles)\b/);
  if (mi) return Number(Number(mi[1]).toFixed(2));
  const km = lower.match(/\b(\d+(?:\.\d+)?)\s*(?:k|km|kilometer|kilometers)\b/);
  if (km) return Number((Number(km[1]) * 0.621371).toFixed(2));
  return 0;
}

function extractRpe(lower: string): number | null {
  const explicit = lower.match(/\brpe\s*[:=]?\s*(\d{1,2}(?:\.\d+)?)\b/) || lower.match(/\b(\d{1,2})\s*\/\s*10\b/);
  if (explicit) {
    const val = Math.round(Number(explicit[1]));
    if (val >= 1 && val <= 10) return val;
  }
  if (/\b(all out|max effort|brutal|crushed|smoked|redline)\b/.test(lower)) return 9;
  if (/\b(hard|tough|threshold|heavy|intense)\b/.test(lower)) return 8;
  if (/\b(moderate|steady|tempo|solid)\b/.test(lower)) return 6;
  if (/\b(easy|light|flush|recovery|zone\s*2)\b/.test(lower)) return 4;
  return null;
}

function detectSorenessRegions(lower: string): string[] {
  const regions: Array<{ label: string; rx: RegExp }> = [
    { label: "shins", rx: /\b(shin|shins|shin\s*splint)\b/ },
    { label: "knees", rx: /\b(knee|knees|patella)\b/ },
    { label: "achilles/calves", rx: /\b(achilles|calf|calves|ankle|ankles)\b/ },
    { label: "hamstrings/hips", rx: /\b(hamstring|hamstrings|hip|hips|groin|glute|glutes|quad|quads)\b/ },
    { label: "shoulders", rx: /\b(shoulder|shoulders|rotator|deltoid)\b/ },
    { label: "lower back", rx: /\b(lower\s*back|lumbar|back\s*(?:tight|sore|pain|ache))\b/ },
    { label: "legs (general)", rx: /\b(heavy\s*legs|sore\s*legs|dead\s*legs|legs\s*(?:felt|are|feel)\s*(?:heavy|sore|cooked|dead|tight))\b/ },
  ];
  const found: string[] = [];
  for (const r of regions) {
    if (r.rx.test(lower)) found.push(r.label);
  }
  return found;
}

export function parseVoiceOrTextCheckIn(
  rawText: string,
  context: QuickCheckInContext = {}
): QuickCheckInResult {
  const { text: sanitizedText, redactedCount: opsecRedactedCount } = sanitizeCheckInText(rawText);
  const lower = sanitizedText.toLowerCase();
  const detectedIntents: QuickCheckInResult["detectedIntents"] = [];
  const memoryTags = new Set<string>();

  // 1. Sleep extraction
  let sleepHours: number | null = null;
  const sleepMatch =
    lower.match(/\bslept\s+(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hours?)?\b/) ||
    lower.match(/\b(\d+(?:\.\d+)?)\s*(?:h|hr|hrs|hours?)\s+(?:of\s+)?sleep\b/);
  if (sleepMatch) {
    const hrs = Number(sleepMatch[1]);
    if (hrs >= 1 && hrs <= 15) {
      sleepHours = Number(hrs.toFixed(1));
      detectedIntents.push("sleep");
      memoryTags.add("sleep");
      if (sleepHours < 6.5) memoryTags.add("sleep-debt");
    }
  }

  // 2. Hydration extraction
  let hydrationOz: number | null = null;
  const ozMatch = lower.match(/\b(\d{1,3})\s*(?:oz|ounces?)\b/);
  const literMatch = lower.match(/\b(\d+(?:\.\d+)?)\s*(?:l|liter|liters)\s*(?:of\s+)?(?:water|electrolytes|hydration)?\b/);
  if (ozMatch && /\b(water|drank|drink|hydrat|electrolyte|bottle|canteen|nalgene)\b/.test(lower)) {
    hydrationOz = Math.min(200, Math.max(4, Math.round(Number(ozMatch[1]))));
    detectedIntents.push("hydration");
    memoryTags.add("hydration");
  } else if (literMatch && /\b(water|drank|drink|hydrat|electrolyte)\b/.test(lower)) {
    hydrationOz = Math.min(200, Math.max(8, Math.round(Number(literMatch[1]) * 33.814)));
    detectedIntents.push("hydration");
    memoryTags.add("hydration");
  }

  // 3. RPE, soreness & fatigue flags
  const rpe = extractRpe(lower);
  const sorenessRegions = detectSorenessRegions(lower);
  const fatigueFlags: string[] = [];
  if (/\b(heavy\s*legs|cooked|smoked|fatigued|drained|exhausted|beat\s*up)\b/.test(lower)) fatigueFlags.push("elevated-fatigue");
  if (/\b(short\s*sleep|poor\s*sleep|bad\s*sleep|barely\s*slept|insomnia)\b/.test(lower) || (sleepHours !== null && sleepHours < 6.5)) {
    fatigueFlags.push("sleep-debt");
    memoryTags.add("sleep-debt");
  }
  if (/\b(sick|fever|cold|ill|sore\s*throat)\b/.test(lower)) {
    fatigueFlags.push("illness-signal");
    memoryTags.add("illness");
  }
  if (sorenessRegions.length > 0) {
    detectedIntents.push("soreness");
    memoryTags.add("soreness");
    if (sorenessRegions.some((r) => ["shins", "knees", "achilles/calves", "hamstrings/hips"].includes(r))) {
      memoryTags.add("lower-limb");
    }
    if (sorenessRegions.includes("shoulders")) {
      memoryTags.add("shoulder");
    }
  }

  // 4. Workout extraction
  let workout: ParsedWorkoutLog | null = null;
  const modality = detectModality(lower);
  if (modality) {
    const durationMinutes = extractDurationMinutes(lower) ?? (modality === "rucking" ? 60 : modality === "yoga" ? 30 : 45);
    const distanceMiles = extractDistanceMiles(lower);
    const packMatch = lower.match(/\b(\d{2,3})\s*(?:lb|lbs|#)\s*(?:pack|ruck|vest)?\b/);
    const packWeightLbs = modality === "rucking" && packMatch ? Number(packMatch[1]) : null;
    const kcalRate: Record<ParsedWorkoutLog["modality"], number> = {
      running: 12,
      rucking: 10.5,
      weightlifting: 7.5,
      swimming: 10.5,
      rowing: 11,
      cycling: 10,
      yoga: 4,
      hiit: 11.5,
    };
    const packBonus = packWeightLbs ? 1 + Math.min(0.35, packWeightLbs / 200) : 1;
    const activeCalories = Math.round(durationMinutes * kcalRate[modality] * packBonus);

    const modLabel: Record<ParsedWorkoutLog["modality"], string> = {
      running: "Run",
      rucking: "Pack Ruck",
      weightlifting: "Strength Session",
      swimming: "Swim",
      rowing: "Erg Row",
      cycling: "Bike / Ride",
      yoga: "Mobility / Yoga",
      hiit: "Tactical HIIT",
    };
    const titleParts = [
      rpe && rpe <= 4 ? "Easy" : rpe && rpe >= 8 ? "Hard" : "",
      distanceMiles > 0 ? `${distanceMiles} mi` : "",
      modLabel[modality],
      packWeightLbs ? `(${packWeightLbs} lb)` : "",
    ].filter(Boolean);

    workout = {
      title: titleParts.join(" "),
      modality,
      durationMinutes,
      distanceMiles,
      packWeightLbs,
      rpe,
      activeCalories,
    };
    detectedIntents.push("workout");
    memoryTags.add(modality);
  }

  // 5. Meal extraction
  let meal: ParsedMealLog | null = null;
  const hasMealCue = /\b(ate|eat|eating|had|breakfast|lunch|dinner|chow|dfac|mre|meal|shake|bar|protein|cal|kcal|carbs)\b/.test(lower);
  const explicitKcal = lower.match(/\b(\d{2,4})\s*(?:cal|cals|kcal|calories)\b/);
  const explicitProt = lower.match(/\b(\d{1,3})\s*g?\s*(?:protein|pro|p\b)/);
  const explicitCarb = lower.match(/\b(\d{1,3})\s*g?\s*(?:carbs?|cho)\b/);
  const explicitFat = lower.match(/\b(\d{1,3})\s*g?\s*(?:fat|fats)\b/);

  if (hasMealCue || explicitKcal || explicitProt) {
    const preset = MEAL_PRESETS.find((p) => p.keywords.some((kw) => lower.includes(kw)));
    if (preset || explicitKcal || explicitProt) {
      const base = preset?.meal ?? {
        name: "Quick-Logged Meal",
        category: lower.includes("breakfast") ? "Breakfast" : lower.includes("dinner") ? "Dinner" : "Lunch / Chow",
        calories: 500,
        proteinGrams: 35,
        carbsGrams: 50,
        fatGrams: 16,
      };
      const proteinGrams = explicitProt ? Number(explicitProt[1]) : base.proteinGrams;
      const carbsGrams = explicitCarb ? Number(explicitCarb[1]) : base.carbsGrams;
      const fatGrams = explicitFat ? Number(explicitFat[1]) : base.fatGrams;
      const calories = explicitKcal ? Number(explicitKcal[1]) : (preset ? base.calories : proteinGrams * 4 + carbsGrams * 4 + fatGrams * 9);
      meal = {
        name: base.name,
        category: base.category,
        calories,
        proteinGrams,
        carbsGrams,
        fatGrams,
      };
      detectedIntents.push("meal");
      memoryTags.add("nutrition");
    }
  }

  if (detectedIntents.length === 0) {
    detectedIntents.push("note");
    memoryTags.add("journal");
  }

  // 6. Guardrail recommendation & Tactical Coach Reply
  const priorLowerLimb = (context.recentSorenessRegions ?? []).some((r) =>
    ["shins", "knees", "achilles/calves", "hamstrings/hips"].includes(r)
  );
  const currentLowerLimb = sorenessRegions.some((r) =>
    ["shins", "knees", "achilles/calves", "hamstrings/hips"].includes(r)
  );
  const currentShoulder = sorenessRegions.includes("shoulders");

  let recommendedGuardrail: QuickCheckInResult["recommendedGuardrail"] = "none";
  if (currentLowerLimb) recommendedGuardrail = "lowerLimbProtect";
  else if (currentShoulder) recommendedGuardrail = "shoulderFriendly";

  const replyParts: string[] = [];
  const loggedSummary: string[] = [];
  if (workout) {
    loggedSummary.push(`${workout.title} (${workout.durationMinutes}m, ~${workout.activeCalories} kcal${workout.rpe ? `, RPE ${workout.rpe}` : ""})`);
  }
  if (meal) {
    loggedSummary.push(`${meal.name} (${meal.calories} kcal, ${meal.proteinGrams}g P)`);
  }
  if (hydrationOz) {
    loggedSummary.push(`+${hydrationOz} oz hydration`);
  }
  if (sleepHours !== null) {
    loggedSummary.push(`sleep updated to ${sleepHours.toFixed(1)}h`);
  }

  if (loggedSummary.length > 0) {
    replyParts.push(`Logged: ${loggedSummary.join(" • ")}.`);
  } else {
    replyParts.push("Saved note to your local SENTINEL Brain memory.");
  }

  const readinessScore = context.readinessScore ?? 80;
  if (currentLowerLimb && priorLowerLimb) {
    replyParts.push(`Pattern alert: recurring lower-limb soreness (${sorenessRegions.join(", ")}) detected in your Brain log. Recommend activating Lower-Limb Guardrail and swapping tomorrow's impact run for low-impact row/swim/bike.`);
  } else if (sorenessRegions.length > 0) {
    replyParts.push(`Noted ${sorenessRegions.join(", ")} in Brain memory. Keep tomorrow's warm-up extended and prioritize 15m mobility/tissue care.`);
  } else if (fatigueFlags.includes("sleep-debt") || readinessScore < 55) {
    replyParts.push(`Recovery advisory: low sleep/readiness detected (Score ${readinessScore}). Auto-deload scaling recommended; prioritize carbs, electrolytes, and early lights-out.`);
  } else if (workout && workout.rpe && workout.rpe >= 8) {
    replyParts.push("High-strain output logged (RPE 8+). Target 40g protein within 60 min and keep tomorrow aerobic Zone 2 or recovery.");
  } else {
    replyParts.push("Readiness and trailing load remain on track — tomorrow stays as planned.");
  }

  if (opsecRedactedCount > 0) {
    replyParts.push(`OPSEC: auto-redacted ${opsecRedactedCount} location/ID token${opsecRedactedCount === 1 ? "" : "s"}.`);
  }

  return {
    sanitizedText,
    opsecRedactedCount,
    detectedIntents,
    workout,
    meal,
    hydrationOz,
    sleepHours,
    rpe,
    sorenessRegions,
    fatigueFlags,
    memoryTags: Array.from(memoryTags),
    recommendedGuardrail,
    coachReply: replyParts.join(" "),
  };
}
