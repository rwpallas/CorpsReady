/**
 * SENTINEL Longitudinal Memory Engine ("The Brain")
 * Synthesizes 30-day & 90-day local training, soreness, sleep, strength, and weigh-in memory
 * into recurring pattern alerts, readiness trajectories, and connected context tags.
 */

export type MemoryEntryType =
  | "checkin"
  | "workout"
  | "injury"
  | "milestone"
  | "weighin"
  | "strength"
  | "deload";

export interface MemoryEntry {
  id: string;
  dateISO: string;
  type: MemoryEntryType;
  summary: string;
  tags: string[];
  rpe?: number | null;
  readinessScore?: number | null;
  sleepHours?: number | null;
  bodyRegion?: string | null;
  weightLbs?: number | null;
  volumeLbs?: number | null;
}

export interface PatternAlert {
  severity: "info" | "caution" | "action";
  code: string;
  title: string;
  detail: string;
  recommendedAction: string;
}

export interface LongitudinalMemorySynthesis {
  totalMemories: number;
  uniqueTags: number;
  totalConnections: number;
  window30d: {
    entriesCount: number;
    avgReadiness: number | null;
    avgRpe: number | null;
    avgSleepHours: number | null;
    sorenessCount: number;
  };
  window90d: {
    entriesCount: number;
    avgReadiness: number | null;
    milestonesCount: number;
  };
  readinessTrend: "IMPROVING" | "STABLE" | "DECLINING";
  recurringSorenessRegions: string[];
  alerts: PatternAlert[];
  topTags: Array<{ tag: string; count: number }>;
  recentMilestones: MemoryEntry[];
  coachBrief: string;
}

function avg(nums: number[]): number | null {
  if (nums.length === 0) return null;
  return Number((nums.reduce((a, b) => a + b, 0) / nums.length).toFixed(1));
}

export function synthesizeLongitudinalMemory(
  entries: MemoryEntry[],
  referenceDate: Date = new Date()
): LongitudinalMemorySynthesis {
  const refMs = referenceDate.getTime();
  const DAY = 86400 * 1000;

  const valid = entries
    .filter((e) => !Number.isNaN(Date.parse(e.dateISO)))
    .sort((a, b) => Date.parse(b.dateISO) - Date.parse(a.dateISO));

  const inDays = (days: number) =>
    valid.filter((e) => {
      const diff = refMs - Date.parse(e.dateISO);
      return diff >= -DAY && diff <= days * DAY;
    });

  const last14 = inDays(14);
  const last21 = inDays(21);
  const last30 = inDays(30);
  const last90 = inDays(90);

  // Tag graph & co-occurrence connections
  const tagCounts = new Map<string, number>();
  let totalConnections = 0;
  for (const e of valid) {
    const uniq = Array.from(new Set((e.tags || []).map((t) => t.toLowerCase().trim()).filter(Boolean)));
    for (const t of uniq) {
      tagCounts.set(t, (tagCounts.get(t) ?? 0) + 1);
    }
    if (uniq.length >= 2) {
      totalConnections += (uniq.length * (uniq.length - 1)) / 2;
    }
  }
  // Also count tag-to-entry edges
  totalConnections += valid.reduce((sum, e) => sum + (e.tags?.length ?? 0), 0);

  const readiness30 = last30.map((e) => e.readinessScore).filter((v): v is number => typeof v === "number");
  const readiness90 = last90.map((e) => e.readinessScore).filter((v): v is number => typeof v === "number");
  const rpe30 = last30.map((e) => e.rpe).filter((v): v is number => typeof v === "number");
  const sleep30 = last30.map((e) => e.sleepHours).filter((v): v is number => typeof v === "number");

  // Trend: compare recent 14d readiness vs prior 15-45d readiness
  const recent14R = last14.map((e) => e.readinessScore).filter((v): v is number => typeof v === "number");
  const priorR = valid
    .filter((e) => {
      const diffDays = (refMs - Date.parse(e.dateISO)) / DAY;
      return diffDays > 14 && diffDays <= 60;
    })
    .map((e) => e.readinessScore)
    .filter((v): v is number => typeof v === "number");

  let readinessTrend: "IMPROVING" | "STABLE" | "DECLINING" = "STABLE";
  const rRecentAvg = avg(recent14R);
  const rPriorAvg = avg(priorR);
  if (rRecentAvg !== null && rPriorAvg !== null) {
    if (rRecentAvg - rPriorAvg >= 3.5) readinessTrend = "IMPROVING";
    else if (rPriorAvg - rRecentAvg >= 3.5) readinessTrend = "DECLINING";
  }

  // Pattern detection: recurring body-region soreness in 21 days
  const regionMap = new Map<string, number>();
  for (const e of last21) {
    if (e.bodyRegion) {
      const r = e.bodyRegion.toLowerCase();
      regionMap.set(r, (regionMap.get(r) ?? 0) + 1);
    }
  }
  const recurringSorenessRegions = Array.from(regionMap.entries())
    .filter(([, count]) => count >= 2)
    .map(([region]) => region);

  const alerts: PatternAlert[] = [];

  if (recurringSorenessRegions.length > 0) {
    const isLower = recurringSorenessRegions.some((r) =>
      /(shin|knee|achilles|calf|ankle|hip|hamstring|foot)/.test(r)
    );
    alerts.push({
      severity: "action",
      code: "RECURRING_SORENESS",
      title: `Recurring Soreness: ${recurringSorenessRegions.join(", ")}`,
      detail: `Flagged ${recurringSorenessRegions.map((r) => `${r} (${regionMap.get(r)}x)`).join(", ")} over the past 21 days.`,
      recommendedAction: isLower
        ? "Enable Lower-Limb Guardrail in Plans and replace 1 impact run with swim/row/bike this week."
        : "Enable Shoulder-Friendly Guardrail and add dedicated mobility & eccentric prehab.",
    });
  }

  const sleepDebtCount = last14.filter(
    (e) => (typeof e.sleepHours === "number" && e.sleepHours < 6.5) || e.tags.includes("sleep-debt")
  ).length;
  if (sleepDebtCount >= 3) {
    alerts.push({
      severity: "caution",
      code: "SLEEP_DEBT_CLUSTER",
      title: `Sleep Debt Cluster (${sleepDebtCount} nights in 14d)`,
      detail: "Multiple nights under 6.5 hrs reduce HRV recovery and elevate injury risk during Build/Peak weeks.",
      recommendedAction: "Cap high-intensity intervals and pull bedtime 30–45 min earlier for 3 consecutive nights.",
    });
  }

  const highRpeCount = inDays(10).filter((e) => typeof e.rpe === "number" && e.rpe >= 8).length;
  if (highRpeCount >= 3) {
    alerts.push({
      severity: "caution",
      code: "HIGH_RPE_STREAK",
      title: `High-RPE Overload Streak (${highRpeCount} hard sessions in 10d)`,
      detail: "Three or more RPE 8–10 sessions in 10 days increases non-functional overreaching risk.",
      recommendedAction: "Insert a Zone 2 aerobic flush or full mobility day before the next threshold effort.",
    });
  }

  if (alerts.length === 0) {
    alerts.push({
      severity: "info",
      code: "NOMINAL_ADAPTATION",
      title: "Adaptation Pattern Nominal",
      detail: "No recurring injury flags or sleep-debt clusters detected across your trailing 21-day memory.",
      recommendedAction: "Maintain current periodized progression and keep logging post-session RPE.",
    });
  }

  const topTags = Array.from(tagCounts.entries())
    .map(([tag, count]) => ({ tag, count }))
    .sort((a, b) => b.count - a.count)
    .slice(0, 8);

  const recentMilestones = last90.filter((e) => e.type === "milestone").slice(0, 5);

  const coachBrief =
    alerts[0].severity === "action"
      ? `${alerts[0].title} — ${alerts[0].recommendedAction}`
      : `30-day Brain readout: ${last30.length} logged memories, readiness ${readinessTrend.toLowerCase()}${avg(readiness30) !== null ? ` (avg ${avg(readiness30)})` : ""}${avg(rpe30) !== null ? `, avg RPE ${avg(rpe30)}` : ""}.`;

  return {
    totalMemories: valid.length,
    uniqueTags: tagCounts.size,
    totalConnections,
    window30d: {
      entriesCount: last30.length,
      avgReadiness: avg(readiness30),
      avgRpe: avg(rpe30),
      avgSleepHours: avg(sleep30),
      sorenessCount: last30.filter((e) => e.type === "injury" || Boolean(e.bodyRegion) || e.tags.includes("soreness")).length,
    },
    window90d: {
      entriesCount: last90.length,
      avgReadiness: avg(readiness90),
      milestonesCount: recentMilestones.length,
    },
    readinessTrend,
    recurringSorenessRegions,
    alerts,
    topTags,
    recentMilestones,
    coachBrief,
  };
}
