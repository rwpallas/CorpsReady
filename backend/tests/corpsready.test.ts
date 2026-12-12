import test from "node:test";
import assert from "node:assert/strict";
import { stripSensitiveLocationData, containsLocationKeys } from "../src/opsec/sanitizer.ts";
import { buildOAuthAuthorizeRequest, normalizeWearablePayload } from "../src/providers/registry.ts";
import { evaluateReadiness, evaluateUSMCBCP } from "../src/analytics/readiness.ts";

test("OPSEC sanitizer recursively removes GPS coordinates, polylines, and unit identifiers", () => {
  const rawStravaWorkout = {
    name: "Camp Pendleton 15-Mile Pack Hike",
    distance: 24140,
    moving_time: 12900,
    average_heartrate: 152,
    start_latlng: [33.3046, -117.3506],
    end_latlng: [33.3102, -117.3499],
    map: {
      id: "a123",
      summary_polyline: "abcd_encoded_base_route_xyz",
    },
    meta: {
      unit_uic: "M12345",
      base_name: "MCB Camp Pendleton",
      elevation_gain_m: 620,
    },
  };

  const sanitized = stripSensitiveLocationData(rawStravaWorkout);
  assert.equal(containsLocationKeys(sanitized), false);
  assert.equal(sanitized.name, "Camp Pendleton 15-Mile Pack Hike");
  assert.equal(sanitized.meta.elevation_gain_m, 620);
  assert.equal("start_latlng" in sanitized, false);
  assert.equal("map" in sanitized, false);
  assert.equal("unit_uic" in sanitized.meta, false);
});

test("OAuth2 PKCE request builder supports WHOOP, Garmin, Oura, Strava, and COROS", () => {
  const providers = ["whoop", "garmin", "oura", "strava", "coros"] as const;
  for (const slug of providers) {
    const req = buildOAuthAuthorizeRequest(slug, "https://api.corpsready.mil.example");
    assert.equal(req.provider, slug);
    assert.equal(req.pkceChallengeMethod, "S256");
    assert.ok(req.authorizeUrl.includes("code_challenge="));
    assert.ok(req.authorizeUrl.includes("code_challenge_method=S256"));
  }
});

test("Wearable normalizer marks opsecGPSStripped and normalizes Strava telemetry", () => {
  const normalized = normalizeWearablePayload("strava", {
    name: "3-Mile PFT Run",
    distance: 4828,
    moving_time: 1140,
    average_heartrate: 176,
    calories: 395,
    start_latlng: [34.75, -77.43],
    summary_polyline: "secret_route",
  });

  assert.equal(normalized.opsecGPSStripped, true);
  assert.equal(normalized.recentWorkouts[0].distanceMiles, 3.0);
  assert.equal(normalized.recentWorkouts[0].durationMinutes, 19);
  assert.equal(containsLocationKeys(normalized), false);
});

test("USMC BCP evaluator applies height-weight table, +1% 250+ bonus, and 285+ exemption", () => {
  // Within weight standard: 70" male max is 192 lbs
  const within = evaluateUSMCBCP({
    age: 24,
    sex: "male",
    heightInches: 70,
    weightLbs: 185,
    pftScore: 260,
    cftScore: 270,
  });
  assert.equal(within.status, "WITHIN_STANDARDS");
  assert.equal(within.maxWeightLbs, 192);
  assert.equal(within.maxBodyFatPercent, 19); // 18% base + 1% bonus for 250+ PFT & CFT

  // Over max weight, but 285+ on BOTH PFT and CFT -> Exempt
  const exempt = evaluateUSMCBCP({
    age: 27,
    sex: "male",
    heightInches: 70,
    weightLbs: 204,
    pftScore: 288,
    cftScore: 292,
  });
  assert.equal(exempt.status, "EXEMPT_285");

  // Over max weight and body fat exceeds cap -> Tape/BCP check required
  const tape = evaluateUSMCBCP({
    age: 27,
    sex: "male",
    heightInches: 70,
    weightLbs: 204,
    bodyFatPercent: 22,
    pftScore: 240,
    cftScore: 245,
  });
  assert.equal(tape.status, "TAPE_REQUIRED");
});

test("Readiness engine distinguishes Peak Output vs. Auto-Deload fatigued state", () => {
  const peak = evaluateReadiness({
    hrvMs: 82,
    baselineHrvMs: 70,
    restingHeartRateBpm: 48,
    baselineRhrBpm: 51,
    sleepHours: 8.1,
    restorativeSleepPercent: 44,
    acuteStrain: 13.0,
    chronicStrain: 12.0,
  });
  assert.equal(peak.band, "PEAK_OUTPUT");
  assert.ok(peak.score >= 85);

  const fatigued = evaluateReadiness({
    hrvMs: 46,
    baselineHrvMs: 72,
    restingHeartRateBpm: 59,
    baselineRhrBpm: 51,
    sleepHours: 4.5,
    restorativeSleepPercent: 22,
    acuteStrain: 19.5,
    chronicStrain: 11.5,
  });
  assert.equal(fatigued.band, "DELOAD_RECOVER");
  assert.ok(fatigued.score < 55);
  assert.ok(fatigued.acwr > 1.5);
});

test("Rolling 7-day physical activity excludes sessions older than 7 days and breaks down by modality", async () => {
  const { aggregateRolling7DayActivity } = await import("../src/analytics/readiness.ts");
  const ref = new Date("2026-12-11T18:00:00Z");

  const result = aggregateRolling7DayActivity(
    [
      // Outside rolling 7-day window (10 days ago) — must be excluded
      { dateISO: "2026-12-01T10:00:00Z", modality: "running", durationMinutes: 90, activeCalories: 900, distanceMiles: 10 },
      // Inside rolling 7-day window
      { dateISO: "2026-12-06T09:00:00Z", modality: "weightlifting", durationMinutes: 60, activeCalories: 420 },
      { dateISO: "2026-12-07T09:00:00Z", modality: "running", durationMinutes: 40, activeCalories: 480, distanceMiles: 4.8 },
      { dateISO: "2026-12-08T12:00:00Z", modality: "swimming", durationMinutes: 45, activeCalories: 460, distanceMiles: 1.2 },
      { dateISO: "2026-12-09T07:30:00Z", modality: "rowing", durationMinutes: 30, activeCalories: 350, distanceMiles: 3.1 },
      { dateISO: "2026-12-10T17:00:00Z", modality: "yoga", durationMinutes: 35, activeCalories: 140 },
      { dateISO: "2026-12-11T06:00:00Z", modality: "running", durationMinutes: 30, activeCalories: 360, distanceMiles: 3.5 },
    ],
    ref
  );

  assert.equal(result.totalSessions, 6);
  assert.equal(result.totalMinutes, 240);
  assert.equal(result.activeDaysCount, 6);
  assert.equal(result.byModality[0].modality, "running");
  assert.equal(result.byModality[0].totalMinutes, 70);
  assert.equal(result.byModality[0].sessionCount, 2);
  assert.equal(result.byModality[0].totalDistanceMiles, 8.3);
  assert.ok(result.byModality.some((m) => m.modality === "swimming" && m.totalMinutes === 45));
  assert.ok(result.byModality.some((m) => m.modality === "rowing" && m.totalMinutes === 30));
  assert.ok(result.byModality.some((m) => m.modality === "weightlifting" && m.totalMinutes === 60));
  assert.ok(result.byModality.some((m) => m.modality === "yoga" && m.totalMinutes === 35));
});

test("Individualized planner supports 50K Ultramarathon and enforces 60m time cap, 1 rest day, and full mobility day", async () => {
  const { synthesizeIndividualizedPlan } = await import("../src/analytics/readiness.ts");

  const strictPlan = synthesizeIndividualizedPlan({
    goal: "ultra50K",
    maxSessionMinutes: 60,
    allowWeekendLongSession: false,
    restDaysPerWeek: 1,
    includeFullMobilityDay: true,
    readinessScore: 84,
    currentPftScore: 268,
    targetPftScore: 290,
    currentCftScore: 282,
    targetCftScore: 295,
  });

  assert.equal(strictPlan.app, "SENTINEL");
  assert.equal(strictPlan.schedule.length, 7);
  assert.equal(strictPlan.restDaysCount, 1);
  assert.equal(strictPlan.hasFullMobilityDay, true);
  assert.equal(strictPlan.pftGoal.pointsNeeded, 22);
  assert.equal(strictPlan.cftGoal.pointsNeeded, 13);
  assert.ok(strictPlan.schedule.every((d) => d.durationMinutes <= 60));

  const weekendLongPlan = synthesizeIndividualizedPlan({
    goal: "ultra50K",
    maxSessionMinutes: 60,
    allowWeekendLongSession: true,
    restDaysPerWeek: 1,
    includeFullMobilityDay: true,
    readinessScore: 84,
  });
  const sat = weekendLongPlan.schedule.find((d) => d.day === "SAT");
  assert.ok(sat && sat.durationMinutes > 60);
});

test("MCO 6100.13A fitness standards enforce exact age- and sex-specific maximums (including age 43)", async () => {
  const { getUSMCFitnessStandards } = await import("../src/analytics/readiness.ts");

  const male43 = getUSMCFitnessStandards(43, "male");
  assert.equal(male43.bracketLabel, "41–45");
  assert.equal(male43.pullUpsMax, 20);
  assert.equal(male43.plankMaxSec, 225);
  assert.equal(male43.runMaxSec, 1110); // 18:30
  assert.equal(male43.mtcMaxSec, 172);  // 2:52
  assert.equal(male43.ammoMaxReps, 106);
  assert.equal(male43.mufMaxSec, 143);  // 2:23

  const female43 = getUSMCFitnessStandards(43, "female");
  assert.equal(female43.bracketLabel, "41–45");
  assert.equal(female43.pullUpsMax, 8);
  assert.equal(female43.ammoMaxReps, 62);

  const male52 = getUSMCFitnessStandards(52, "male");
  assert.equal(male52.bracketLabel, "51+");
  assert.equal(male52.pullUpsMax, 18);
  assert.equal(male52.ammoMaxReps, 95);
});

test("All 6 military service branches enforce exact age- and gender-tailored fitness test caps", async () => {
  const { getServiceFitnessStandards } = await import("../src/analytics/readiness.ts");

  // Army AFT (Age 43 -> 42-46)
  const armyM43 = getServiceFitnessStandards("army", 43, "male") as any;
  assert.equal(armyM43.maxCompositeScore, 500);
  assert.equal(armyM43.standards.bracketLabel, "42–46");
  assert.equal(armyM43.standards.deadliftMaxLbs, 350);
  assert.equal(armyM43.standards.hrpMaxReps, 57);
  assert.equal(armyM43.standards.run2MiMaxSec, 845); // 14:05

  const armyF43 = getServiceFitnessStandards("army", 43, "female") as any;
  assert.equal(armyF43.standards.deadliftMaxLbs, 210);
  assert.equal(armyF43.standards.hrpMaxReps, 40);

  // Navy PRT (Age 43 -> 40-44)
  const navyM43 = getServiceFitnessStandards("navy", 43, "male") as any;
  assert.equal(navyM43.standards.bracketLabel, "40–44");
  assert.equal(navyM43.standards.pushUpsMax, 72);
  assert.equal(navyM43.standards.plankMaxSec, 184); // 3:04
  assert.equal(navyM43.standards.run15MiMaxSec, 570); // 9:30

  const navyF43 = getServiceFitnessStandards("navy", 43, "female") as any;
  assert.equal(navyF43.standards.pushUpsMax, 41);

  // Air Force PFRA & Space Force HPA (Age 43 -> 40-44)
  const afM43 = getServiceFitnessStandards("airForce", 43, "male") as any;
  assert.equal(afM43.standards.bracketLabel, "40–44");
  assert.equal(afM43.standards.pushUpsMax, 52);
  assert.equal(afM43.standards.plankMaxSec, 200); // 3:20
  assert.equal(afM43.standards.run2MiMaxSec, 845); // 14:05

  const sfF43 = getServiceFitnessStandards("spaceForce", 43, "female") as any;
  assert.equal(sfF43.testName, "Space Force HPA");
  assert.equal(sfF43.standards.pushUpsMax, 39);

  // Coast Guard PFT (Age 43 -> 40-44, 1-min push-ups)
  const cgM43 = getServiceFitnessStandards("coastGuard", 43, "male") as any;
  assert.equal(cgM43.standards.bracketLabel, "40–44");
  assert.equal(cgM43.standards.pushUpsMax, 44);
  assert.equal(cgM43.standards.plankMaxSec, 184);
});

test("Nutrition label OCR parser extracts calories, protein, carbs, fat, and sodium from MRE & bar labels", async () => {
  const { parseNutritionLabelText } = await import("../src/nutrition/scanner.ts");
  const sampleMreLabel = `
    Nutrition Facts
    Serving Size 1 Pouch
    Calories 420
    Total Fat 14g
    Sodium 980mg
    Total Carbohydrate 52g
    Protein 22g
  `;
  const parsed = parseNutritionLabelText(sampleMreLabel);
  assert.ok(parsed);
  assert.equal(parsed.calories, 420);
  assert.equal(parsed.fatGrams, 14);
  assert.equal(parsed.sodiumMg, 980);
  assert.equal(parsed.carbsGrams, 52);
  assert.equal(parsed.proteinGrams, 22);
  assert.equal(parsed.exifStripped, true);
});

test("Plated meal vision analyzer rejects unstripped EXIF payloads and returns structured macros when stripped", async () => {
  const { analyzePlatedMealPhoto } = await import("../src/nutrition/scanner.ts");
  await assert.rejects(
    () => analyzePlatedMealPhoto({ opsecExifStripped: false, mealHint: "DFAC chicken plate" }),
    /OPSEC_VIOLATION/
  );

  const ok = await analyzePlatedMealPhoto({ opsecExifStripped: true, mealHint: "Steak and sweet potato" });
  assert.equal(ok.exifStripped, true);
  assert.ok(ok.calories > 500);
  assert.ok(ok.proteinGrams >= 40);
});

test("Wearable export file parser ingests Garmin CSV, WHOOP CSV, Shortcuts JSON, and TCX while stripping GPS", async () => {
  const { parseWearableExportFile } = await import("../src/providers/registry.ts");

  const garminCsv = [
    "Activity Type,Title,Distance,Calories,Duration,Latitude,Longitude",
    "Rucking,Heavy Pack Hike 55lb,6.2,890,78,33.2145,-117.3891",
  ].join("\n");
  const gRes = parseWearableExportFile(garminCsv, "garmin-connect.csv");
  assert.equal(gRes.opsecGPSStripped, true);
  assert.equal(gRes.workouts.length, 1);
  assert.equal(gRes.workouts[0].modality, "rucking");
  assert.equal(gRes.workouts[0].durationMinutes, 78);
  assert.equal(gRes.workouts[0].distanceMiles, 6.2);
  assert.equal(containsLocationKeys(gRes), false);

  const whoopCsv = [
    "Cycle start time,Resting heart rate (bpm),Heart rate variability (ms),Day Strain,Energy burned (cal),Sleep hours",
    "2026-12-12,47,85,15.4,1140,8.1",
  ].join("\n");
  const wRes = parseWearableExportFile(whoopCsv, "whoop-cycles.csv");
  assert.equal(wRes.biometrics.hrvMs, 85);
  assert.equal(wRes.biometrics.restingHeartRateBpm, 47);
  assert.equal(wRes.biometrics.sleepHours, 8.1);
  assert.equal(wRes.biometrics.dailyStrain, 15.4);

  const shortcutsJson = JSON.stringify({
    hrv: 79,
    rhr: 49,
    sleepHours: 7.7,
    activeCalories: 940,
    latitude: 33.3046,
    longitude: -117.3506,
    summary_polyline: "secret_base_route",
  });
  const jRes = parseWearableExportFile(shortcutsJson, "apple-shortcuts.json");
  assert.equal(jRes.opsecGPSStripped, true);
  assert.equal(jRes.biometrics.hrvMs, 79);
  assert.equal(containsLocationKeys(jRes), false);

  const tcxXml = `<TrainingCenterDatabase><Activities><Activity Sport="Running"><Lap><TotalTimeSeconds>2400</TotalTimeSeconds><DistanceMeters>8046.7</DistanceMeters><Calories>620</Calories><Track><Trackpoint><Position><LatitudeDegrees>34.6789</LatitudeDegrees><LongitudeDegrees>-77.3456</LongitudeDegrees></Position></Trackpoint></Track></Lap></Activity></Activities></TrainingCenterDatabase>`;
  const tRes = parseWearableExportFile(tcxXml, "field-run.tcx");
  assert.equal(tRes.opsecGPSStripped, true);
  assert.equal(tRes.workouts[0].modality, "running");
  assert.equal(tRes.workouts[0].durationMinutes, 40);
  assert.equal(tRes.workouts[0].distanceMiles, 5.0);
  assert.equal(containsLocationKeys(tRes), false);
});

test("OAuth2 code exchange returns clear sandbox metadata when provider secrets are unset", async () => {
  const { exchangeOAuthCode } = await import("../src/providers/registry.ts");
  const result = await exchangeOAuthCode({
    slug: "oura",
    code: "test-auth-code",
    baseUrl: "https://sentinel-api.example.com",
  });
  assert.equal(result.mode, "sandbox");
  assert.equal(result.configured, false);
  assert.equal(result.provider, "oura");
});

test("Macro exporter builds OPSEC-sanitized CSV and JSON with advisory notices and DAILY TOTAL row", async () => {
  const { buildMacroExportCSV, buildMacroExportJSON } = await import("../src/nutrition/exporter.ts");
  const samplePayload = {
    serviceBranch: "usmc",
    exportedAtISO: "2026-12-12T15:00:00Z",
    targets: { calories: 3100, proteinGrams: 185, carbsGrams: 370, fatGrams: 85, hydrationOz: 112, sodiumMg: 3400 },
    hydrationLoggedOz: 80,
    readiness: { score: 88, hrvMs: 78, restingHeartRateBpm: 49, sleepHours: 7.8, dailyStrain: 14.1 },
    meals: [
      { name: "DFAC Chicken, Rice & Broccoli", category: "Lunch", calories: 640, proteinGrams: 54, carbsGrams: 72, fatGrams: 12 },
      { name: "4-Egg Omelet + Oatmeal", category: "Breakfast", calories: 690, proteinGrams: 42, carbsGrams: 64, fatGrams: 28 },
    ],
  };

  const csv = buildMacroExportCSV(samplePayload);
  assert.ok(csv.includes('"DFAC Chicken, Rice & Broccoli"'));
  assert.ok(csv.includes("DAILY TOTAL,Summary,1330,96,136,40"));

  const json = buildMacroExportJSON(samplePayload);
  assert.equal(json.app, "SENTINEL");
  assert.equal(json.advisoryOnly, true);
  assert.equal(json.notMedicalAdvice, true);
  assert.equal(json.opsecGPSStripped, true);
  assert.equal(json.totals.calories, 1330);
  assert.equal(json.totals.proteinGrams, 96);
});

test("Macro export scheduler evaluates due frequencies and enforces HTTPS-only OPSEC webhook policy", async () => {
  const { isExportDue, computeNextExportISO, dispatchAutomatedExport } = await import("../src/nutrition/exporter.ts");
  const now = new Date("2026-12-12T21:00:00Z");

  assert.equal(isExportDue({ enabled: false, frequency: "daily", format: "csv", scheduledHourLocal: 21 }, now), false);
  assert.equal(isExportDue({ enabled: true, frequency: "manual", format: "csv", scheduledHourLocal: 21 }, now), false);
  assert.equal(isExportDue({ enabled: true, frequency: "onMeal", format: "json", scheduledHourLocal: 21 }, now), true);
  assert.equal(isExportDue({ enabled: true, frequency: "daily", format: "csv", scheduledHourLocal: 21, lastExportedAtISO: "2026-12-12T10:00:00Z" }, now), false);
  assert.equal(isExportDue({ enabled: true, frequency: "daily", format: "csv", scheduledHourLocal: 21, lastExportedAtISO: "2026-12-11T10:00:00Z" }, now), true);
  assert.equal(isExportDue({ enabled: true, frequency: "rolling7d", format: "csv", scheduledHourLocal: 21, lastExportedAtISO: "2026-12-01T10:00:00Z" }, now), true);

  assert.ok(computeNextExportISO({ enabled: true, frequency: "daily", format: "csv", scheduledHourLocal: 21 }, now));

  const payload = {
    serviceBranch: "navy",
    targets: { calories: 2900, proteinGrams: 170, carbsGrams: 340, fatGrams: 80, hydrationOz: 100, sodiumMg: 3000 },
    hydrationLoggedOz: 64,
    meals: [{ name: "Ship Galley Salmon", category: "Dinner", calories: 580, proteinGrams: 46, carbsGrams: 42, fatGrams: 22 }],
  };

  await assert.rejects(
    () => dispatchAutomatedExport({ enabled: true, frequency: "daily", format: "csv", scheduledHourLocal: 21, webhookUrl: "http://insecure.example.com/hook" }, payload),
    /OPSEC_WEBHOOK_POLICY/
  );

  const localRes = await dispatchAutomatedExport({ enabled: true, frequency: "daily", format: "csv", scheduledHourLocal: 21 }, payload);
  assert.equal(localRes.webhookDelivered, false);
  assert.ok(localRes.csv.includes("DAILY TOTAL"));
});

test("Sleep upload parser accurately handles WHOOP minutes + Deep/REM, multi-row Garmin Sleep (7h 45m), and Oura seconds JSON", async () => {
  const { parseWearableExportFile } = await import("../src/providers/registry.ts");

  // 1. WHOOP Cycles CSV with asleep/deep/REM in minutes
  const whoopMinCsv = [
    "Cycle start time,Recovery score %,Resting heart rate (bpm),Heart rate variability (ms),Day Strain,Energy burned (cal),Asleep duration (min),Deep (SWS) duration (min),REM duration (min)",
    "2026-12-12,86,47,85,15.4,1140,486,108,112",
  ].join("\n");
  const wRes = parseWearableExportFile(whoopMinCsv, "whoop-sleeps.csv");
  assert.equal(wRes.biometrics.sleepHours, 8.1);
  assert.equal(wRes.biometrics.restorativeSleepPercent, 45);

  // 2. Multi-row Garmin Sleep CSV (oldest first -> must pick newest date 2026-12-12, ignore Sleep Score)
  const garminSleepCsv = [
    "Date,Sleep Score,Total Sleep,Deep Sleep,REM Sleep,Resting Heart Rate,HRV",
    "2026-12-11,72,6h 15m,1h 05m,1h 15m,54,61",
    "2026-12-12,88,7h 45m,1h 45m,1h 50m,48,81",
  ].join("\n");
  const gRes = parseWearableExportFile(garminSleepCsv, "garmin-sleep.csv");
  assert.equal(gRes.biometrics.sleepHours, 7.8);
  assert.equal(gRes.biometrics.restorativeSleepPercent, 46);
  assert.equal(gRes.biometrics.hrvMs, 81);
  assert.equal(gRes.biometrics.restingHeartRateBpm, 48);

  // 3. Oura JSON with sleep durations in seconds
  const ouraJson = JSON.stringify({
    data: [
      { day: "2026-12-11", total_sleep_duration: 21600, deep_sleep_duration: 3600, rem_sleep_duration: 3600, average_hrv: 60 },
      { day: "2026-12-12", total_sleep_duration: 27900, deep_sleep_duration: 5400, rem_sleep_duration: 6300, average_hrv: 78, lowest_heart_rate: 48 },
    ],
  });
  const oRes = parseWearableExportFile(ouraJson, "oura-sleep.json");
  assert.equal(oRes.biometrics.sleepHours, 7.75);
  assert.equal(oRes.biometrics.restorativeSleepPercent, 42);
  assert.equal(oRes.biometrics.hrvMs, 78);
});

test("Sleep parser never mistakes timestamps, scores, or naps for 12.0 hrs and handles Garmin Duration column", async () => {
  const { parseWearableExportFile } = await import("../src/providers/registry.ts");

  // WHOOP sleeps.csv with timestamp columns BEFORE Asleep duration (min) and a Nap=true row on top
  const whoopTrickyCsv = [
    "Cycle start time,Sleep onset,Wake onset,Nap,Sleep performance %,Asleep duration (min),Deep (SWS) duration (min),REM duration (min)",
    "2026-12-12 13:00:00,2026-12-12 13:15:00,2026-12-12 13:45:00,true,100,30,5,5",
    "2026-12-11 22:30:00,2026-12-11 22:35:00,2026-12-12 06:00:00,false,88,444,98,95",
  ].join("\n");
  const wRes = parseWearableExportFile(whoopTrickyCsv, "sleeps.csv");
  assert.equal(wRes.biometrics.sleepHours, 7.4);
  assert.equal(wRes.biometrics.restorativeSleepPercent, 43);
  assert.equal(wRes.workouts.length, 0);

  // Garmin Sleep CSV with Sleep Start Time, Bedtime, and plain "Duration" column
  const garminTrickyCsv = [
    "Date,Sleep Start Time,Bedtime,Sleep Score,Duration,Deep,REM",
    "2026-12-12,2026-12-11 22:15:00,10:15 PM,84,7h 24m,1h 30m,1h 45m",
  ].join("\n");
  const gRes = parseWearableExportFile(garminTrickyCsv, "Sleep.csv");
  assert.equal(gRes.biometrics.sleepHours, 7.4);
  assert.equal(gRes.biometrics.restorativeSleepPercent, 44);
  assert.equal(gRes.workouts.length, 0);

  // Timestamp-only sleep column must return undefined (never clamped to 12)
  const timestampOnlyCsv = [
    "Date,Sleep Start,Calories",
    "2026-12-12,2026-12-11 22:15:00,650",
  ].join("\n");
  const tRes = parseWearableExportFile(timestampOnlyCsv, "activities.csv");
  assert.equal(tRes.biometrics.sleepHours, undefined);
});

test("Voice/text check-in parser extracts workouts, meals, hydration, soreness, and redacts OPSEC coordinates", async () => {
  const { parseVoiceOrTextCheckIn } = await import("../src/intelligence/checkin.ts");

  const res = parseVoiceOrTextCheckIn(
    "Easy 45 min run 5 miles near 33.3046, -117.3506 grid 11S MS 67234 86123, slight shin soreness, RPE 5. Ate chicken and rice bowl 650 cal 48g protein and drank 24 oz water.",
    { readinessScore: 78, recentSorenessRegions: ["shins"] }
  );

  assert.equal(res.opsecRedactedCount, 2);
  assert.ok(res.sanitizedText.includes("[GPS_REDACTED]"));
  assert.ok(res.sanitizedText.includes("[GRID_REDACTED]"));
  assert.ok(res.workout);
  assert.equal(res.workout.modality, "running");
  assert.equal(res.workout.durationMinutes, 45);
  assert.equal(res.workout.distanceMiles, 5);
  assert.equal(res.workout.rpe, 5);
  assert.ok(res.meal);
  assert.equal(res.meal.calories, 650);
  assert.equal(res.meal.proteinGrams, 48);
  assert.equal(res.hydrationOz, 24);
  assert.ok(res.sorenessRegions.includes("shins"));
  assert.equal(res.recommendedGuardrail, "lowerLimbProtect");
  assert.ok(res.coachReply.toLowerCase().includes("recurring lower-limb"));
});

test("Longitudinal Brain memory engine computes 30d/90d rollups and recurring injury & sleep-debt alerts", async () => {
  const { synthesizeLongitudinalMemory } = await import("../src/intelligence/memory.ts");
  const ref = new Date("2026-12-12T12:00:00Z");

  const synthesis = synthesizeLongitudinalMemory(
    [
      { id: "m1", dateISO: "2026-12-11T08:00:00Z", type: "injury", summary: "Left shin tightness after 6mi tempo", tags: ["running", "lower-limb", "soreness"], rpe: 8, readinessScore: 66, sleepHours: 6.0, bodyRegion: "shins" },
      { id: "m2", dateISO: "2026-12-09T07:30:00Z", type: "checkin", summary: "Heavy legs after field night", tags: ["rucking", "sleep-debt", "soreness"], rpe: 8, readinessScore: 62, sleepHours: 5.8, bodyRegion: "shins" },
      { id: "m3", dateISO: "2026-12-06T09:00:00Z", type: "workout", summary: "Hard 10mi pack ruck", tags: ["rucking", "sleep-debt"], rpe: 9, readinessScore: 68, sleepHours: 6.1 },
      { id: "m4", dateISO: "2026-11-10T10:00:00Z", type: "milestone", summary: "Hit 290 mock USMC PFT (20 pull-ups, 19:20 3-mi)", tags: ["pft", "milestone", "running"], readinessScore: 86, sleepHours: 7.9 },
    ],
    ref
  );

  assert.equal(synthesis.totalMemories, 4);
  assert.ok(synthesis.totalConnections > 5);
  assert.equal(synthesis.window30d.entriesCount, 3);
  assert.equal(synthesis.window90d.milestonesCount, 1);
  assert.equal(synthesis.readinessTrend, "DECLINING");
  assert.ok(synthesis.recurringSorenessRegions.includes("shins"));
  assert.ok(synthesis.alerts.some((a) => a.code === "RECURRING_SORENESS"));
  assert.ok(synthesis.alerts.some((a) => a.code === "SLEEP_DEBT_CLUSTER"));
  assert.ok(synthesis.alerts.some((a) => a.code === "HIGH_RPE_STREAK"));
});

test("Periodized training planner builds Base -> Build -> Peak -> Taper countdown with 4th-week deloads", async () => {
  const { buildPeriodizedBlock, synthesizeIndividualizedPlan } = await import("../src/analytics/readiness.ts");

  const block = buildPeriodizedBlock({
    serviceBranch: "usmc",
    goal: "marathon",
    maxSessionMinutes: 60,
    allowWeekendLongSession: true,
    restDaysPerWeek: 1,
    includeFullMobilityDay: true,
    readinessScore: 84,
    referenceDateISO: "2026-12-12T00:00:00Z",
    targetDateISO: "2027-04-03T00:00:00Z", // 16 weeks out
    activeWeek: 4,
  });

  assert.equal(block.totalWeeks, 16);
  assert.equal(block.weeks.length, 16);
  assert.equal(block.weeks[0].phase, "BASE");
  assert.equal(block.weeks[15].phase, "TAPER");
  assert.equal(block.weeks[3].isDeloadWeek, true); // Week 4 deload
  assert.ok(block.phaseBreakdown.BASE >= 4);
  assert.ok(block.phaseBreakdown.BUILD >= 4);
  assert.ok(block.phaseBreakdown.PEAK >= 2);
  assert.equal(block.phaseBreakdown.TAPER, 2);
  assert.ok(block.weeks[15].volumeMultiplier < 0.65);

  const plan = synthesizeIndividualizedPlan({
    serviceBranch: "usmc",
    goal: "marathon",
    maxSessionMinutes: 60,
    allowWeekendLongSession: true,
    restDaysPerWeek: 1,
    includeFullMobilityDay: true,
    readinessScore: 84,
    referenceDateISO: "2026-12-12T00:00:00Z",
    targetDateISO: "2027-04-03T00:00:00Z",
    activeWeek: 4,
  });
  assert.equal(plan.deloadApplied, true);
  assert.equal(plan.periodizedBlock.activeWeek, 4);
});

test("Wearable export parser ingests Strength CSV and Withings Smart Scale CSV (OPSEC-safe)", async () => {
  const { parseWearableExportFile } = await import("../src/providers/registry.ts");

  const strengthCsv = [
    "title,start_time,end_time,exercise_title,set_index,weight_lbs,reps,rpe",
    "Tactical Lower & Pull,2026-12-12 06:00:00,2026-12-12 06:55:00,Trap Bar Deadlift,0,315,5,8",
    "Tactical Lower & Pull,2026-12-12 06:00:00,2026-12-12 06:55:00,Trap Bar Deadlift,1,335,3,8.5",
    "Tactical Lower & Pull,2026-12-12 06:00:00,2026-12-12 06:55:00,Weighted Pull Up,0,45,8,8",
  ].join("\n");
  const hRes = parseWearableExportFile(strengthCsv, "strength_workouts.csv") as any;
  assert.equal(hRes.opsecGPSStripped, true);
  assert.equal(hRes.workouts[0].modality, "weightlifting");
  assert.equal(hRes.workouts[0].durationMinutes, 55);
  assert.equal(hRes.strengthSummary.totalSets, 3);
  assert.equal(hRes.strengthSummary.totalVolumeLbs, 315 * 5 + 335 * 3 + 45 * 8);
  assert.equal(hRes.strengthSummary.topLifts[0].exercise, "Trap Bar Deadlift");
  assert.ok(hRes.strengthSummary.topLifts[0].estimated1RM >= 365);

  const withingsCsv = [
    "Date,Weight (lb),Fat Mass (lb),Muscle Mass (lb),Waist (in)",
    "2026-12-01,186.4,28.9,149.2,34.0",
    "2026-12-12,183.2,26.0,149.6,33.2",
  ].join("\n");
  const wRes = parseWearableExportFile(withingsCsv, "withings_weight.csv") as any;
  assert.equal(wRes.opsecGPSStripped, true);
  assert.equal(wRes.bodyComposition.weightLbs, 183.2);
  assert.equal(wRes.bodyComposition.bodyFatPercent, 14.2);
  assert.equal(wRes.bodyComposition.muscleMassLbs, 149.6);
  assert.equal(wRes.bodyComposition.waistInches, 33.2);
  assert.equal(wRes.bodyComposition.deltaLbs, -3.2);
  assert.equal(wRes.bodyComposition.history.length, 2);
});





