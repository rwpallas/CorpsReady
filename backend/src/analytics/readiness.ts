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

export type TrainingPhase = "BASE" | "BUILD" | "PEAK" | "TAPER";

export interface PlanConstraintsInput {
  serviceBranch?: ServiceBranch;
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
  targetDateISO?: string;
  referenceDateISO?: string;
  totalWeeks?: number;
  activeWeek?: number;
}

export interface PeriodizedWeekSummary {
  weekNumber: number;
  phase: TrainingPhase;
  isDeloadWeek: boolean;
  volumeMultiplier: number;
  focusTitle: string;
  keyWorkout: string;
  weeklyTargetMinutes: number;
  startDateISO: string;
}

export interface PeriodizedBlockResult {
  app: "SENTINEL";
  serviceBranch: ServiceBranch;
  goal: string;
  targetDateISO: string;
  daysUntilEvent: number;
  totalWeeks: number;
  activeWeek: number;
  currentPhase: TrainingPhase;
  phaseBreakdown: Record<TrainingPhase, number>;
  weeks: PeriodizedWeekSummary[];
}

const DEFAULT_GOAL_WEEKS: Record<string, number> = {
  pftPeak: 8,
  cftPeak: 8,
  bcpRecomp: 8,
  heavyHike15: 10,
  marathon: 16,
  tacticalSelection: 16,
  ultra50K: 18,
  ironman: 20,
  custom: 12,
};

export function buildPeriodizedBlock(input: PlanConstraintsInput): PeriodizedBlockResult {
  const refDate = input.referenceDateISO ? new Date(input.referenceDateISO) : new Date();
  const safeRef = Number.isNaN(refDate.getTime()) ? new Date() : refDate;
  const defaultWeeks = DEFAULT_GOAL_WEEKS[input.goal] ?? 12;

  let totalWeeks = input.totalWeeks ? Math.min(28, Math.max(4, Math.round(input.totalWeeks))) : defaultWeeks;
  let targetDate = new Date(safeRef.getTime() + totalWeeks * 7 * 86400 * 1000);
  if (input.targetDateISO) {
    const parsedTarget = new Date(input.targetDateISO);
    if (!Number.isNaN(parsedTarget.getTime())) {
      targetDate = parsedTarget;
      const diffDays = Math.max(7, Math.ceil((targetDate.getTime() - safeRef.getTime()) / (86400 * 1000)));
      totalWeeks = Math.min(28, Math.max(4, Math.ceil(diffDays / 7)));
    }
  }

  const daysUntilEvent = Math.max(0, Math.ceil((targetDate.getTime() - safeRef.getTime()) / (86400 * 1000)));
  const taperWeeks = totalWeeks >= 12 ? 2 : 1;
  const peakWeeks = totalWeeks >= 10 ? Math.max(2, Math.round(totalWeeks * 0.18)) : 1;
  const remaining = Math.max(2, totalWeeks - taperWeeks - peakWeeks);
  const baseWeeks = Math.max(1, Math.round(remaining * 0.48));
  const buildWeeks = Math.max(1, remaining - baseWeeks);

  const phaseBreakdown: Record<TrainingPhase, number> = {
    BASE: baseWeeks,
    BUILD: buildWeeks,
    PEAK: peakWeeks,
    TAPER: taperWeeks,
  };

  const trainingDaysPerWeek = Math.max(2, 7 - Math.min(3, Math.max(0, Math.round(input.restDaysPerWeek))));
  const cap = Math.max(25, Math.round(input.maxSessionMinutes));
  const baseWeeklyMins = trainingDaysPerWeek * Math.min(cap, 60) + (input.allowWeekendLongSession ? 40 : 0);

  const weeks: PeriodizedWeekSummary[] = [];
  for (let w = 1; w <= totalWeeks; w++) {
    let phase: TrainingPhase = "BASE";
    if (w > baseWeeks + buildWeeks + peakWeeks) phase = "TAPER";
    else if (w > baseWeeks + buildWeeks) phase = "PEAK";
    else if (w > baseWeeks) phase = "BUILD";

    const isDeloadWeek = (phase === "BASE" || phase === "BUILD") && w % 4 === 0 && w < totalWeeks - taperWeeks;
    let volumeMultiplier = 0.85;
    if (phase === "BASE") volumeMultiplier = isDeloadWeek ? 0.72 : Number((0.78 + (w / Math.max(1, baseWeeks)) * 0.14).toFixed(2));
    else if (phase === "BUILD") volumeMultiplier = isDeloadWeek ? 0.75 : Number((0.92 + ((w - baseWeeks) / Math.max(1, buildWeeks)) * 0.12).toFixed(2));
    else if (phase === "PEAK") volumeMultiplier = 1.05;
    else volumeMultiplier = w === totalWeeks ? 0.58 : 0.72;

    const focusMap: Record<TrainingPhase, { focus: string; key: string }> = {
      BASE: {
        focus: isDeloadWeek ? "Base Absorption & Recovery Microcycle" : "Aerobic Base & Structural Durability",
        key: input.goal === "ultra50K" ? "Zone 2 Long Trail Volume + Pull-Up Strength" : "Zone 2 Aerobic Base + Compound Strength",
      },
      BUILD: {
        focus: isDeloadWeek ? "Mid-Block Deload & Tissue Reset" : "Threshold Progression & Event-Specific Load",
        key: input.goal === "ultra50K" ? "Back-to-Back Trail Long Runs + Threshold Climbs" : "Event-Pace Threshold Intervals + Loaded Carry",
      },
      PEAK: {
        focus: "Peak Specificity & Dress Rehearsal",
        key: "Full Event-Pace Simulation / Mock Fitness Test Check",
      },
      TAPER: {
        focus: w === totalWeeks ? "Event Week Sharpening & Glycogen Peak" : "Taper Volume Drop & Neuromuscular Pop",
        key: w === totalWeeks ? "Short Strides, Mobility & Target Test / Race Execution" : "Reduced Volume + Brief Race-Pace Openers",
      },
    };

    const weekStart = new Date(safeRef.getTime() + (w - 1) * 7 * 86400 * 1000);
    weeks.push({
      weekNumber: w,
      phase,
      isDeloadWeek,
      volumeMultiplier,
      focusTitle: focusMap[phase].focus,
      keyWorkout: focusMap[phase].key,
      weeklyTargetMinutes: Math.round(baseWeeklyMins * volumeMultiplier),
      startDateISO: weekStart.toISOString().slice(0, 10),
    });
  }

  const activeWeek = Math.min(totalWeeks, Math.max(1, Math.round(input.activeWeek ?? 1)));
  const currentPhase = weeks[activeWeek - 1]?.phase ?? "BASE";

  return {
    app: "SENTINEL",
    serviceBranch: input.serviceBranch ?? "usmc",
    goal: input.goal,
    targetDateISO: targetDate.toISOString().slice(0, 10),
    daysUntilEvent,
    totalWeeks,
    activeWeek,
    currentPhase,
    phaseBreakdown,
    weeks,
  };
}

export function synthesizeIndividualizedPlan(input: PlanConstraintsInput) {
  const cap = Math.max(25, Math.round(input.maxSessionMinutes));
  const restDays = Math.min(3, Math.max(0, Math.round(input.restDaysPerWeek)));
  const periodizedBlock = buildPeriodizedBlock(input);
  const activeWeekObj = periodizedBlock.weeks[periodizedBlock.activeWeek - 1];
  const deload = input.readinessScore < 55 || Boolean(activeWeekObj?.isDeloadWeek);
  const scaleFactor = activeWeekObj ? activeWeekObj.volumeMultiplier : 1.0;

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
    const scaledMins = Math.max(20, Math.round(next.mins * (allowLong ? Math.max(0.65, scaleFactor) : Math.min(1.0, scaleFactor))));
    return {
      day,
      title: next.title,
      modality: next.modality,
      durationMinutes: allowLong ? scaledMins : Math.min(scaledMins, cap),
    };
  });

  return {
    app: "SENTINEL",
    serviceBranch: input.serviceBranch ?? "usmc",
    goal: input.goal,
    customGoalTitle: input.customGoalTitle ?? null,
    deloadApplied: deload,
    restDaysCount: schedule.filter((d) => d.modality === "rest").length,
    hasFullMobilityDay: schedule.some((d) => d.modality === "yoga"),
    pftGoal: { current: currentPftScore, target: targetPftScore, pointsNeeded: pftPointsNeeded },
    cftGoal: { current: currentCftScore, target: targetCftScore, pointsNeeded: cftPointsNeeded },
    periodizedBlock,
    schedule,
  };
}

export type ServiceBranch = "usmc" | "army" | "navy" | "airForce" | "spaceForce" | "coastGuard";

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

const ARMY_AFT_MALE = [
  { maxAge: 21, bracketLabel: "17–21", deadliftMaxLbs: 340, deadliftMinLbs: 150, hrpMaxReps: 58, hrpMinReps: 15, sdcMaxSec: 89,  sdcMinSec: 148, plankMaxSec: 220, plankMinSec: 90, run2MiMaxSec: 802, run2MiMinSec: 1197 },
  { maxAge: 26, bracketLabel: "22–26", deadliftMaxLbs: 350, deadliftMinLbs: 150, hrpMaxReps: 61, hrpMinReps: 14, sdcMaxSec: 90,  sdcMinSec: 151, plankMaxSec: 215, plankMinSec: 85, run2MiMaxSec: 805, run2MiMinSec: 1185 },
  { maxAge: 31, bracketLabel: "27–31", deadliftMaxLbs: 350, deadliftMinLbs: 150, hrpMaxReps: 62, hrpMinReps: 14, sdcMaxSec: 90,  sdcMinSec: 152, plankMaxSec: 210, plankMinSec: 80, run2MiMaxSec: 805, run2MiMinSec: 1185 },
  { maxAge: 36, bracketLabel: "32–36", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 60, hrpMinReps: 13, sdcMaxSec: 93,  sdcMinSec: 156, plankMaxSec: 205, plankMinSec: 75, run2MiMaxSec: 822, run2MiMinSec: 1244 },
  { maxAge: 41, bracketLabel: "37–41", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 59, hrpMinReps: 12, sdcMaxSec: 96,  sdcMinSec: 161, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 822, run2MiMinSec: 1244 },
  { maxAge: 46, bracketLabel: "42–46", deadliftMaxLbs: 350, deadliftMinLbs: 140, hrpMaxReps: 57, hrpMinReps: 11, sdcMaxSec: 100, sdcMinSec: 165, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 845, run2MiMinSec: 1324 },
  { maxAge: 51, bracketLabel: "47–51", deadliftMaxLbs: 340, deadliftMinLbs: 140, hrpMaxReps: 55, hrpMinReps: 11, sdcMaxSec: 105, sdcMinSec: 173, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 870, run2MiMinSec: 1324 },
  { maxAge: 56, bracketLabel: "52–56", deadliftMaxLbs: 330, deadliftMinLbs: 140, hrpMaxReps: 51, hrpMinReps: 10, sdcMaxSec: 112, sdcMinSec: 180, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 909, run2MiMinSec: 1370 },
  { maxAge: 61, bracketLabel: "57–61", deadliftMaxLbs: 250, deadliftMinLbs: 140, hrpMaxReps: 46, hrpMinReps: 10, sdcMaxSec: 118, sdcMinSec: 192, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 928, run2MiMinSec: 1416 },
  { maxAge: 99, bracketLabel: "62+",   deadliftMaxLbs: 230, deadliftMinLbs: 140, hrpMaxReps: 43, hrpMinReps: 10, sdcMaxSec: 129, sdcMinSec: 196, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 928, run2MiMinSec: 1416 },
];

const ARMY_AFT_FEMALE = [
  { maxAge: 21, bracketLabel: "17–21", deadliftMaxLbs: 220, deadliftMinLbs: 120, hrpMaxReps: 53, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 220, plankMinSec: 90, run2MiMaxSec: 960,  run2MiMinSec: 1375 },
  { maxAge: 26, bracketLabel: "22–26", deadliftMaxLbs: 230, deadliftMinLbs: 120, hrpMaxReps: 50, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 215, plankMinSec: 85, run2MiMaxSec: 930,  run2MiMinSec: 1365 },
  { maxAge: 31, bracketLabel: "27–31", deadliftMaxLbs: 240, deadliftMinLbs: 120, hrpMaxReps: 48, hrpMinReps: 11, sdcMaxSec: 115, sdcMinSec: 195, plankMaxSec: 210, plankMinSec: 80, run2MiMaxSec: 930,  run2MiMinSec: 1365 },
  { maxAge: 36, bracketLabel: "32–36", deadliftMaxLbs: 230, deadliftMinLbs: 120, hrpMaxReps: 47, hrpMinReps: 11, sdcMaxSec: 119, sdcMinSec: 202, plankMaxSec: 205, plankMinSec: 75, run2MiMaxSec: 948,  run2MiMinSec: 1370 },
  { maxAge: 41, bracketLabel: "37–41", deadliftMaxLbs: 220, deadliftMinLbs: 120, hrpMaxReps: 43, hrpMinReps: 10, sdcMaxSec: 122, sdcMinSec: 207, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 951,  run2MiMinSec: 1379 },
  { maxAge: 46, bracketLabel: "42–46", deadliftMaxLbs: 210, deadliftMinLbs: 120, hrpMaxReps: 40, hrpMinReps: 10, sdcMaxSec: 129, sdcMinSec: 222, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 960,  run2MiMinSec: 1395 },
  { maxAge: 51, bracketLabel: "47–51", deadliftMaxLbs: 200, deadliftMinLbs: 120, hrpMaxReps: 38, hrpMinReps: 10, sdcMaxSec: 131, sdcMinSec: 231, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 990,  run2MiMinSec: 1410 },
  { maxAge: 56, bracketLabel: "52–56", deadliftMaxLbs: 190, deadliftMinLbs: 120, hrpMaxReps: 36, hrpMinReps: 10, sdcMaxSec: 138, sdcMinSec: 243, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1019, run2MiMinSec: 1440 },
  { maxAge: 61, bracketLabel: "57–61", deadliftMaxLbs: 170, deadliftMinLbs: 120, hrpMaxReps: 24, hrpMinReps: 10, sdcMaxSec: 146, sdcMinSec: 288, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1038, run2MiMinSec: 1488 },
  { maxAge: 99, bracketLabel: "62+",   deadliftMaxLbs: 170, deadliftMinLbs: 120, hrpMaxReps: 24, hrpMinReps: 10, sdcMaxSec: 146, sdcMinSec: 288, plankMaxSec: 200, plankMinSec: 70, run2MiMaxSec: 1038, run2MiMinSec: 1500 },
];

const NAVY_PRT_MALE = [
  { maxAge: 19, bracketLabel: "17–19", pushUpsMax: 92, pushUpsMin: 42, uscgPushUpsMax: 67, uscgPushUpsMin: 30, plankMaxSec: 204, plankMinSec: 71, run15MiMaxSec: 495, run15MiMinSec: 765 },
  { maxAge: 24, bracketLabel: "20–24", pushUpsMax: 87, pushUpsMin: 37, uscgPushUpsMax: 67, uscgPushUpsMin: 30, plankMaxSec: 200, plankMinSec: 70, run15MiMaxSec: 510, run15MiMinSec: 810 },
  { maxAge: 29, bracketLabel: "25–29", pushUpsMax: 84, pushUpsMin: 34, uscgPushUpsMax: 62, uscgPushUpsMin: 27, plankMaxSec: 196, plankMinSec: 69, run15MiMaxSec: 535, run15MiMinSec: 840 },
  { maxAge: 34, bracketLabel: "30–34", pushUpsMax: 80, pushUpsMin: 31, uscgPushUpsMax: 57, uscgPushUpsMin: 24, plankMaxSec: 192, plankMinSec: 67, run15MiMaxSec: 560, run15MiMinSec: 870 },
  { maxAge: 39, bracketLabel: "35–39", pushUpsMax: 76, pushUpsMin: 27, uscgPushUpsMax: 51, uscgPushUpsMin: 21, plankMaxSec: 188, plankMinSec: 66, run15MiMaxSec: 565, run15MiMinSec: 900 },
  { maxAge: 44, bracketLabel: "40–44", pushUpsMax: 72, pushUpsMin: 24, uscgPushUpsMax: 44, uscgPushUpsMin: 18, plankMaxSec: 184, plankMinSec: 65, run15MiMaxSec: 570, run15MiMinSec: 930 },
  { maxAge: 49, bracketLabel: "45–49", pushUpsMax: 68, pushUpsMin: 21, uscgPushUpsMax: 44, uscgPushUpsMin: 15, plankMaxSec: 181, plankMinSec: 63, run15MiMaxSec: 573, run15MiMinSec: 968 },
  { maxAge: 54, bracketLabel: "50–54", pushUpsMax: 64, pushUpsMin: 19, uscgPushUpsMax: 36, uscgPushUpsMin: 12, plankMaxSec: 177, plankMinSec: 62, run15MiMaxSec: 575, run15MiMinSec: 1005 },
  { maxAge: 59, bracketLabel: "55–59", pushUpsMax: 60, pushUpsMin: 10, uscgPushUpsMax: 33, uscgPushUpsMin: 12, plankMaxSec: 174, plankMinSec: 61, run15MiMaxSec: 642, run15MiMinSec: 1029 },
  { maxAge: 64, bracketLabel: "60–64", pushUpsMax: 57, pushUpsMin: 8,  uscgPushUpsMax: 30, uscgPushUpsMin: 11, plankMaxSec: 170, plankMinSec: 60, run15MiMaxSec: 681, run15MiMinSec: 1132 },
  { maxAge: 99, bracketLabel: "65+",   pushUpsMax: 48, pushUpsMin: 4,  uscgPushUpsMax: 30, uscgPushUpsMin: 11, plankMaxSec: 167, plankMinSec: 58, run15MiMaxSec: 701, run15MiMinSec: 1235 },
];

const NAVY_PRT_FEMALE = [
  { maxAge: 19, bracketLabel: "17–19", pushUpsMax: 51, pushUpsMin: 19, uscgPushUpsMax: 47, uscgPushUpsMin: 15, plankMaxSec: 194, plankMinSec: 61, run15MiMaxSec: 569, run15MiMinSec: 900 },
  { maxAge: 24, bracketLabel: "20–24", pushUpsMax: 48, pushUpsMin: 16, uscgPushUpsMax: 47, uscgPushUpsMin: 15, plankMaxSec: 190, plankMinSec: 60, run15MiMaxSec: 587, run15MiMinSec: 930 },
  { maxAge: 29, bracketLabel: "25–29", pushUpsMax: 46, pushUpsMin: 13, uscgPushUpsMax: 47, uscgPushUpsMin: 14, plankMaxSec: 186, plankMinSec: 59, run15MiMaxSec: 617, run15MiMinSec: 968 },
  { maxAge: 34, bracketLabel: "30–34", pushUpsMax: 44, pushUpsMin: 11, uscgPushUpsMax: 46, uscgPushUpsMin: 11, plankMaxSec: 182, plankMinSec: 58, run15MiMaxSec: 646, run15MiMinSec: 1005 },
  { maxAge: 39, bracketLabel: "35–39", pushUpsMax: 43, pushUpsMin: 9,  uscgPushUpsMax: 42, uscgPushUpsMin: 10, plankMaxSec: 179, plankMinSec: 56, run15MiMaxSec: 651, run15MiMinSec: 1020 },
  { maxAge: 44, bracketLabel: "40–44", pushUpsMax: 41, pushUpsMin: 7,  uscgPushUpsMax: 38, uscgPushUpsMin: 8,  plankMaxSec: 175, plankMinSec: 55, run15MiMaxSec: 656, run15MiMinSec: 1035 },
  { maxAge: 49, bracketLabel: "45–49", pushUpsMax: 40, pushUpsMin: 5,  uscgPushUpsMax: 37, uscgPushUpsMin: 7,  plankMaxSec: 172, plankMinSec: 54, run15MiMaxSec: 658, run15MiMinSec: 1043 },
  { maxAge: 54, bracketLabel: "50–54", pushUpsMax: 38, pushUpsMin: 2,  uscgPushUpsMax: 35, uscgPushUpsMin: 6,  plankMaxSec: 168, plankMinSec: 53, run15MiMaxSec: 660, run15MiMinSec: 1050 },
  { maxAge: 59, bracketLabel: "55–59", pushUpsMax: 30, pushUpsMin: 2,  uscgPushUpsMax: 28, uscgPushUpsMin: 5,  plankMaxSec: 165, plankMinSec: 52, run15MiMaxSec: 743, run15MiMinSec: 1114 },
  { maxAge: 64, bracketLabel: "60–64", pushUpsMax: 26, pushUpsMin: 2,  uscgPushUpsMax: 21, uscgPushUpsMin: 4,  plankMaxSec: 162, plankMinSec: 51, run15MiMaxSec: 814, run15MiMinSec: 1183 },
  { maxAge: 99, bracketLabel: "65+",   pushUpsMax: 22, pushUpsMin: 1,  uscgPushUpsMax: 21, uscgPushUpsMin: 4,  plankMaxSec: 158, plankMinSec: 50, run15MiMaxSec: 885, run15MiMinSec: 1252 },
];

const DAF_MALE = [
  { maxAge: 24, bracketLabel: "Under 25", pushUpsMax: 67, pushUpsMin: 30, plankMaxSec: 220, plankMinSec: 95, run2MiMaxSec: 805,  run2MiMinSec: 1185 },
  { maxAge: 29, bracketLabel: "25–29",    pushUpsMax: 63, pushUpsMin: 28, plankMaxSec: 215, plankMinSec: 90, run2MiMaxSec: 815,  run2MiMinSec: 1195 },
  { maxAge: 34, bracketLabel: "30–34",    pushUpsMax: 60, pushUpsMin: 26, plankMaxSec: 210, plankMinSec: 85, run2MiMaxSec: 822,  run2MiMinSec: 1244 },
  { maxAge: 39, bracketLabel: "35–39",    pushUpsMax: 56, pushUpsMin: 23, plankMaxSec: 205, plankMinSec: 80, run2MiMaxSec: 836,  run2MiMinSec: 1276 },
  { maxAge: 44, bracketLabel: "40–44",    pushUpsMax: 52, pushUpsMin: 21, plankMaxSec: 200, plankMinSec: 75, run2MiMaxSec: 845,  run2MiMinSec: 1324 },
  { maxAge: 49, bracketLabel: "45–49",    pushUpsMax: 49, pushUpsMin: 19, plankMaxSec: 195, plankMinSec: 70, run2MiMaxSec: 870,  run2MiMinSec: 1347 },
  { maxAge: 54, bracketLabel: "50–54",    pushUpsMax: 45, pushUpsMin: 17, plankMaxSec: 190, plankMinSec: 65, run2MiMaxSec: 909,  run2MiMinSec: 1370 },
  { maxAge: 59, bracketLabel: "55–59",    pushUpsMax: 42, pushUpsMin: 14, plankMaxSec: 185, plankMinSec: 60, run2MiMaxSec: 928,  run2MiMinSec: 1416 },
  { maxAge: 99, bracketLabel: "60+",      pushUpsMax: 38, pushUpsMin: 12, plankMaxSec: 180, plankMinSec: 55, run2MiMaxSec: 1018, run2MiMinSec: 1440 },
];

const DAF_FEMALE = [
  { maxAge: 24, bracketLabel: "Under 25", pushUpsMax: 50, pushUpsMin: 15, plankMaxSec: 215, plankMinSec: 90, run2MiMaxSec: 930,  run2MiMinSec: 1523 },
  { maxAge: 29, bracketLabel: "25–29",    pushUpsMax: 47, pushUpsMin: 14, plankMaxSec: 210, plankMinSec: 85, run2MiMaxSec: 955,  run2MiMinSec: 1540 },
  { maxAge: 34, bracketLabel: "30–34",    pushUpsMax: 44, pushUpsMin: 12, plankMaxSec: 205, plankMinSec: 80, run2MiMaxSec: 970,  run2MiMinSec: 1575 },
  { maxAge: 39, bracketLabel: "35–39",    pushUpsMax: 42, pushUpsMin: 11, plankMaxSec: 200, plankMinSec: 75, run2MiMaxSec: 972,  run2MiMinSec: 1590 },
  { maxAge: 44, bracketLabel: "40–44",    pushUpsMax: 39, pushUpsMin: 10, plankMaxSec: 195, plankMinSec: 70, run2MiMaxSec: 1005, run2MiMinSec: 1612 },
  { maxAge: 49, bracketLabel: "45–49",    pushUpsMax: 36, pushUpsMin: 8,  plankMaxSec: 190, plankMinSec: 65, run2MiMaxSec: 1015, run2MiMinSec: 1635 },
  { maxAge: 54, bracketLabel: "50–54",    pushUpsMax: 34, pushUpsMin: 7,  plankMaxSec: 185, plankMinSec: 60, run2MiMaxSec: 1030, run2MiMinSec: 1685 },
  { maxAge: 59, bracketLabel: "55–59",    pushUpsMax: 31, pushUpsMin: 5,  plankMaxSec: 180, plankMinSec: 55, run2MiMaxSec: 1063, run2MiMinSec: 1720 },
  { maxAge: 99, bracketLabel: "60+",      pushUpsMax: 28, pushUpsMin: 3,  plankMaxSec: 175, plankMinSec: 50, run2MiMaxSec: 1100, run2MiMinSec: 1780 },
];

export function getServiceFitnessStandards(branch: ServiceBranch, age: number, sex: Sex) {
  if (branch === "usmc") {
    return {
      branch,
      testName: "USMC PFT & CFT",
      orderReference: "MCO 6100.13A w/ Admin CH-5",
      maxCompositeScore: 300,
      standards: getUSMCFitnessStandards(age, sex),
    };
  }
  if (branch === "army") {
    const tbl = sex === "female" ? ARMY_AFT_FEMALE : ARMY_AFT_MALE;
    const row = tbl.find((r) => age <= r.maxAge) ?? tbl[tbl.length - 1];
    return {
      branch,
      testName: "Army Fitness Test (AFT)",
      orderReference: "Army Directive 2025-06 (Jun 2025)",
      maxCompositeScore: 500,
      standards: row,
    };
  }
  if (branch === "navy" || branch === "coastGuard") {
    const tbl = sex === "female" ? NAVY_PRT_FEMALE : NAVY_PRT_MALE;
    const row = tbl.find((r) => age <= r.maxAge) ?? tbl[tbl.length - 1];
    const isCG = branch === "coastGuard";
    return {
      branch,
      testName: isCG ? "Coast Guard PFT" : "Navy PRT",
      orderReference: isCG ? "COMDTINST 6100.1 (Jul 2026)" : "Navy PRT Guide-5A (Dec 2025)",
      maxCompositeScore: 100,
      standards: {
        bracketLabel: row.bracketLabel,
        pushUpsMax: isCG ? row.uscgPushUpsMax : row.pushUpsMax,
        pushUpsMin: isCG ? row.uscgPushUpsMin : row.pushUpsMin,
        plankMaxSec: row.plankMaxSec,
        plankMinSec: row.plankMinSec,
        run15MiMaxSec: row.run15MiMaxSec,
        run15MiMinSec: row.run15MiMinSec,
      },
    };
  }
  const tbl = sex === "female" ? DAF_FEMALE : DAF_MALE;
  const row = tbl.find((r) => age <= r.maxAge) ?? tbl[tbl.length - 1];
  const isSF = branch === "spaceForce";
  return {
    branch,
    testName: isSF ? "Space Force HPA" : "Air Force PFRA",
    orderReference: isSF ? "SPFMAN 36-2905 (Jan 2026)" : "AFMAN 36-2905 (Mar 2026)",
    maxCompositeScore: 100,
    standards: row,
  };
}



