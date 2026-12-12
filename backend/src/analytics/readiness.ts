/**
 * Shared USMC BCP, PFT/CFT, Readiness, and Macronutrient calculation engine
 * mirroring the iOS Swift domain services for end-to-end verification and API parity.
 */

export type Sex = "male" | "female";

const MALE_MAX_WEIGHT: Record<number, number> = {
  58: 132, 59: 136, 60: 141, 61: 145, 62: 150, 63: 155,
  64: 160, 65: 165, 66: 170, 67: 175, 68: 181, 69: 186,
  70: 192, 71: 197, 72: 203, 73: 208, 74: 214, 75: 220,
  76: 226, 77: 232, 78: 238, 79: 244, 80: 250,
};

const FEMALE_MAX_WEIGHT: Record<number, number> = {
  58: 120, 59: 124, 60: 128, 61: 132, 62: 137, 63: 141,
  64: 146, 65: 150, 66: 155, 67: 160, 68: 165, 69: 170,
  70: 175, 71: 180, 72: 185, 73: 190, 74: 195, 75: 201,
  76: 206, 77: 212, 78: 217, 79: 223, 80: 228,
};

export function evaluateUSMCBCP(params: {
  age: number;
  sex: Sex;
  heightInches: number;
  weightLbs: number;
  bodyFatPercent?: number;
  pftScore: number;
  cftScore: number;
}) {
  const clampedH = Math.min(80, Math.max(58, Math.round(params.heightInches)));
  const maxWeightLbs = params.sex === "male" ? MALE_MAX_WEIGHT[clampedH] : FEMALE_MAX_WEIGHT[clampedH];

  let baseMaxBF = params.sex === "male" ? 18 : 26;
  if (params.age >= 26 && params.age <= 35) baseMaxBF += 1;
  else if (params.age >= 36 && params.age <= 45) baseMaxBF += 2;
  else if (params.age >= 46) baseMaxBF += 3;

  const bonusBF = params.pftScore >= 250 && params.cftScore >= 250 ? 1 : 0;
  const maxBodyFatPercent = baseMaxBF + bonusBF;

  let status: "EXEMPT_285" | "WITHIN_STANDARDS" | "TAPE_REQUIRED" = "TAPE_REQUIRED";
  if (params.pftScore >= 285 && params.cftScore >= 285) {
    status = "EXEMPT_285";
  } else if (params.weightLbs <= maxWeightLbs) {
    status = "WITHIN_STANDARDS";
  } else if (typeof params.bodyFatPercent === "number" && params.bodyFatPercent <= maxBodyFatPercent) {
    status = "WITHIN_STANDARDS";
  }

  return {
    status,
    maxWeightLbs,
    weightMarginLbs: Number((maxWeightLbs - params.weightLbs).toFixed(1)),
    maxBodyFatPercent,
  };
}

export function evaluateReadiness(params: {
  hrvMs: number;
  baselineHrvMs: number;
  restingHeartRateBpm: number;
  baselineRhrBpm: number;
  sleepHours: number;
  restorativeSleepPercent: number;
  acuteStrain: number;
  chronicStrain: number;
}) {
  const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));

  const hrvDeltaPct = ((params.hrvMs - params.baselineHrvMs) / Math.max(1, params.baselineHrvMs)) * 100;
  const rhrDeltaBpm = params.restingHeartRateBpm - params.baselineRhrBpm;

  const hrvScore = clamp(75 + hrvDeltaPct * 2.2, 15, 100);
  const rhrScore = clamp(82 - rhrDeltaBpm * 5.0, 20, 100);
  const sleepScore = clamp(
    clamp(params.sleepHours / 8.0, 0.35, 1.05) * 88 + clamp((params.restorativeSleepPercent - 30) * 0.8, -12, 15),
    15,
    100
  );

  const acwr = params.acuteStrain / Math.max(6, params.chronicStrain);
  let acwrScore = 92;
  if (acwr > 1.5) acwrScore = 35;
  else if (acwr > 1.3) acwrScore = 65;
  else if (acwr < 0.8) acwrScore = 78;

  const score = Math.round(clamp(hrvScore * 0.35 + rhrScore * 0.2 + sleepScore * 0.25 + acwrScore * 0.2, 10, 99));
  const band = score >= 80 ? "PEAK_OUTPUT" : score >= 55 ? "OPERATIONAL" : "DELOAD_RECOVER";

  return {
    score,
    band,
    hrvDeltaPct: Number(hrvDeltaPct.toFixed(1)),
    rhrDeltaBpm: Number(rhrDeltaBpm.toFixed(1)),
    acwr: Number(acwr.toFixed(2)),
  };
}

export type ActivityModality =
  | "running"
  | "rucking"
  | "weightlifting"
  | "swimming"
  | "rowing"
  | "cycling"
  | "yoga"
  | "hiit";

export interface ActivitySessionInput {
  dateISO: string;
  modality: ActivityModality;
  durationMinutes: number;
  activeCalories: number;
  distanceMiles?: number;
}

export function aggregateRolling7DayActivity(
  sessions: ActivitySessionInput[],
  referenceDate: Date = new Date()
) {
  const windowEnd = new Date(referenceDate);
  const windowStart = new Date(referenceDate);
  windowStart.setUTCHours(0, 0, 0, 0);
  windowStart.setUTCDate(windowStart.getUTCDate() - 6);

  const inWindow = sessions.filter((s) => {
    const dt = new Date(s.dateISO);
    return !Number.isNaN(dt.getTime()) && dt >= windowStart && dt <= windowEnd;
  });

  const totalMinutes = inWindow.reduce((sum, s) => sum + s.durationMinutes, 0);
  const totalActiveCalories = inWindow.reduce((sum, s) => sum + s.activeCalories, 0);
  const activeDays = new Set(inWindow.map((s) => new Date(s.dateISO).toISOString().slice(0, 10))).size;

  const map = new Map<
    ActivityModality,
    { totalMinutes: number; sessionCount: number; activeCalories: number; totalDistanceMiles: number }
  >();

  for (const s of inWindow) {
    const existing = map.get(s.modality) ?? {
      totalMinutes: 0,
      sessionCount: 0,
      activeCalories: 0,
      totalDistanceMiles: 0,
    };
    existing.totalMinutes += s.durationMinutes;
    existing.sessionCount += 1;
    existing.activeCalories += s.activeCalories;
    existing.totalDistanceMiles += s.distanceMiles ?? 0;
    map.set(s.modality, existing);
  }

  const byModality = Array.from(map.entries())
    .map(([modality, stats]) => ({
      modality,
      ...stats,
      totalDistanceMiles: Number(stats.totalDistanceMiles.toFixed(2)),
      sharePercent: totalMinutes > 0 ? Number(((stats.totalMinutes / totalMinutes) * 100).toFixed(1)) : 0,
    }))
    .sort((a, b) => b.totalMinutes - a.totalMinutes);

  return {
    windowStartISO: windowStart.toISOString(),
    windowEndISO: windowEnd.toISOString(),
    totalMinutes,
    totalSessions: inWindow.length,
    totalActiveCalories,
    activeDaysCount: activeDays,
    byModality,
  };
}

export interface PlanConstraintsInput {
  goal: string;
  customGoalTitle?: string;
  maxSessionMinutes: number;
  allowWeekendLongSession: boolean;
  restDaysPerWeek: number;
  includeFullMobilityDay: boolean;
  readinessScore: number;
  currentPftScore?: number;
  targetPftScore?: number;
  currentCftScore?: number;
  targetCftScore?: number;
}

export function synthesizeIndividualizedPlan(input: PlanConstraintsInput) {
  const cap = Math.max(25, Math.round(input.maxSessionMinutes));
  const restDays = Math.min(3, Math.max(0, Math.round(input.restDaysPerWeek)));
  const deload = input.readinessScore < 55;
  const daySlots = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"];
  const restSlots = new Set(["SUN", "WED", "FRI"].slice(0, restDays));
  const mobilityDay = input.includeFullMobilityDay ? (restSlots.has("THU") ? "TUE" : "THU") : null;

  const targetPftScore = Math.min(300, Math.max(150, Math.round(input.targetPftScore ?? 285)));
  const targetCftScore = Math.min(300, Math.max(150, Math.round(input.targetCftScore ?? 285)));
  const currentPftScore = input.currentPftScore ?? 275;
  const currentCftScore = input.currentCftScore ?? 280;
  const pftPointsNeeded = Math.max(0, targetPftScore - currentPftScore);
  const cftPointsNeeded = Math.max(0, targetCftScore - currentCftScore);

  const baseQueue =
    input.goal === "ultra50K"
      ? [
          { title: "Trail Durability & Pull-Up Strength", modality: "weightlifting", mins: 50 },
          { title: "Uphill Tempo & Threshold Trail Run", modality: "running", mins: 55 },
          { title: "Mid-Week Aerobic Volume Run", modality: "running", mins: 60 },
          { title: "Back-to-Back Fatigue Prep Run", modality: "running", mins: 50 },
          { title: "50K Long Trail Endurance Run", modality: "running", mins: deload ? 105 : 175, weekendLong: true },
        ]
      : [
          { title: `${input.customGoalTitle || "Mission Goal"}: Strength & PFT`, modality: "weightlifting", mins: 55 },
          { title: "Threshold Speed / Conditioning", modality: "running", mins: 50 },
          { title: "Aerobic Zone 2 Base", modality: "running", mins: 50 },
          { title: "Tactical Power & Core", modality: "hiit", mins: 45 },
          { title: "Long Endurance / Ruck Progression", modality: "rucking", mins: deload ? 75 : 120, weekendLong: true },
        ];

  const queue = [...baseQueue];
  const schedule = daySlots.map((day) => {
    if (restSlots.has(day)) {
      return { day, title: "Full Rest & Recovery", modality: "rest", durationMinutes: 0 };
    }
    if (day === mobilityDay) {
      return { day, title: "Full Mobility, Yoga & Tissue Care", modality: "yoga", durationMinutes: Math.min(cap, 45) };
    }
    const next = queue.shift() ?? { title: "Optional Zone 2 Flush", modality: "running", mins: 35 };
    const allowLong = Boolean((next as any).weekendLong && input.allowWeekendLongSession && day === "SAT");
    return {
      day,
      title: next.title,
      modality: next.modality,
      durationMinutes: allowLong ? next.mins : Math.min(next.mins, cap),
    };
  });

  return {
    app: "ATHENA",
    goal: input.goal,
    customGoalTitle: input.customGoalTitle ?? null,
    deloadApplied: deload,
    restDaysCount: schedule.filter((d) => d.modality === "rest").length,
    hasFullMobilityDay: schedule.some((d) => d.modality === "yoga"),
    pftGoal: { current: currentPftScore, target: targetPftScore, pointsNeeded: pftPointsNeeded },
    cftGoal: { current: currentCftScore, target: targetCftScore, pointsNeeded: cftPointsNeeded },
    schedule,
  };
}

export interface USMCFitnessBracketStandards {
  bracketLabel: string;
  pullUpsMax: number;
  pullUpsMin: number;
  pullUpsMinPoints: number;
  plankMaxSec: number;
  plankMinSec: number;
  runMaxSec: number;
  runMinSec: number;
  mtcMaxSec: number;
  mtcMinSec: number;
  ammoMaxReps: number;
  ammoMinReps: number;
  mufMaxSec: number;
  mufMinSec: number;
}

const MALE_MCO_STANDARDS: Array<{ maxAge: number; std: USMCFitnessBracketStandards }> = [
  { maxAge: 20, std: { bracketLabel: "17–20", pullUpsMax: 20, pullUpsMin: 4, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1080, runMinSec: 1660, mtcMaxSec: 160, mtcMinSec: 225, ammoMaxReps: 106, ammoMinReps: 62, mufMaxSec: 127, mufMinSec: 197 } },
  { maxAge: 25, std: { bracketLabel: "21–25", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1080, runMinSec: 1660, mtcMaxSec: 158, mtcMinSec: 225, ammoMaxReps: 115, ammoMinReps: 67, mufMaxSec: 124, mufMinSec: 198 } },
  { maxAge: 30, std: { bracketLabel: "26–30", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1080, runMinSec: 1680, mtcMaxSec: 159, mtcMinSec: 228, ammoMaxReps: 116, ammoMinReps: 67, mufMaxSec: 125, mufMinSec: 202 } },
  { maxAge: 35, std: { bracketLabel: "31–35", pullUpsMax: 23, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1080, runMinSec: 1700, mtcMaxSec: 162, mtcMinSec: 231, ammoMaxReps: 120, ammoMinReps: 67, mufMaxSec: 130, mufMinSec: 210 } },
  { maxAge: 40, std: { bracketLabel: "36–40", pullUpsMax: 21, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1080, runMinSec: 1720, mtcMaxSec: 165, mtcMinSec: 238, ammoMaxReps: 110, ammoMinReps: 67, mufMaxSec: 136, mufMinSec: 222 } },
  { maxAge: 45, std: { bracketLabel: "41–45", pullUpsMax: 20, pullUpsMin: 5, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1110, runMinSec: 1760, mtcMaxSec: 172, mtcMinSec: 251, ammoMaxReps: 106, ammoMinReps: 66, mufMaxSec: 143, mufMinSec: 239 } },
  { maxAge: 50, std: { bracketLabel: "46–50", pullUpsMax: 19, pullUpsMin: 4, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1140, runMinSec: 1800, mtcMaxSec: 181, mtcMinSec: 268, ammoMaxReps: 100, ammoMinReps: 65, mufMaxSec: 160, mufMinSec: 254 } },
  { maxAge: 99, std: { bracketLabel: "51+",   pullUpsMax: 18, pullUpsMin: 3, pullUpsMinPoints: 40, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1170, runMinSec: 1980, mtcMaxSec: 185, mtcMinSec: 307, ammoMaxReps: 95,  ammoMinReps: 16, mufMaxSec: 172, mufMinSec: 369 } },
];

const FEMALE_MCO_STANDARDS: Array<{ maxAge: number; std: USMCFitnessBracketStandards }> = [
  { maxAge: 20, std: { bracketLabel: "17–20", pullUpsMax: 7,  pullUpsMin: 1, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1260, runMinSec: 1850, mtcMaxSec: 199, mtcMinSec: 276, ammoMaxReps: 66, ammoMinReps: 30, mufMaxSec: 175, mufMinSec: 293 } },
  { maxAge: 25, std: { bracketLabel: "21–25", pullUpsMax: 11, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1260, runMinSec: 1850, mtcMaxSec: 193, mtcMinSec: 281, ammoMaxReps: 74, ammoMinReps: 30, mufMaxSec: 165, mufMinSec: 274 } },
  { maxAge: 30, std: { bracketLabel: "26–30", pullUpsMax: 12, pullUpsMin: 4, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1260, runMinSec: 1870, mtcMaxSec: 190, mtcMinSec: 285, ammoMaxReps: 75, ammoMinReps: 30, mufMaxSec: 162, mufMinSec: 280 } },
  { maxAge: 35, std: { bracketLabel: "31–35", pullUpsMax: 11, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1260, runMinSec: 1890, mtcMaxSec: 192, mtcMinSec: 286, ammoMaxReps: 72, ammoMinReps: 30, mufMaxSec: 169, mufMinSec: 284 } },
  { maxAge: 40, std: { bracketLabel: "36–40", pullUpsMax: 10, pullUpsMin: 3, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1260, runMinSec: 1910, mtcMaxSec: 198, mtcMinSec: 295, ammoMaxReps: 70, ammoMinReps: 30, mufMaxSec: 173, mufMinSec: 296 } },
  { maxAge: 45, std: { bracketLabel: "41–45", pullUpsMax: 8,  pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1290, runMinSec: 1950, mtcMaxSec: 205, mtcMinSec: 298, ammoMaxReps: 62, ammoMinReps: 28, mufMaxSec: 177, mufMinSec: 301 } },
  { maxAge: 50, std: { bracketLabel: "46–50", pullUpsMax: 6,  pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1320, runMinSec: 2010, mtcMaxSec: 219, mtcMinSec: 326, ammoMaxReps: 53, ammoMinReps: 26, mufMaxSec: 215, mufMinSec: 306 } },
  { maxAge: 99, std: { bracketLabel: "51+",   pullUpsMax: 4,  pullUpsMin: 2, pullUpsMinPoints: 60, plankMaxSec: 225, plankMinSec: 70, runMaxSec: 1350, runMinSec: 2160, mtcMaxSec: 235, mtcMinSec: 352, ammoMaxReps: 44, ammoMinReps: 6,  mufMaxSec: 224, mufMinSec: 393 } },
];

export function getUSMCFitnessStandards(age: number, sex: Sex): USMCFitnessBracketStandards {
  const table = sex === "female" ? FEMALE_MCO_STANDARDS : MALE_MCO_STANDARDS;
  return (table.find((row) => age <= row.maxAge) ?? table[table.length - 1]).std;
}



