import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

/// Primary on-device Apple HealthKit manager.
/// Operates fully offline without network access and serves as the canonical bridge for Apple Watch
/// and third-party wearables that write into Apple Health.
@MainActor
public final class HealthKitManager: ObservableObject {
    @Published public var isAuthorized: Bool = false
    @Published public var lastSyncDate: Date?
    @Published public var latestSnapshot: BiometricSnapshot?
    @Published public var authorizationError: String?

    #if canImport(HealthKit)
    private let healthStore = HKHealthStore()
    #endif

    public init() {}

    public func requestAuthorization() async {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            authorizationError = "HealthKit is unavailable on this device."
            return
        }

        let readTypes: Set<HKObjectType> = Set([
            HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
            HKQuantityType.quantityType(forIdentifier: .restingHeartRate),
            HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
            HKQuantityType.quantityType(forIdentifier: .vo2Max),
            HKQuantityType.quantityType(forIdentifier: .respiratoryRate),
            HKQuantityType.quantityType(forIdentifier: .bodyMass),
            HKQuantityType.quantityType(forIdentifier: .height),
            HKCategoryType.categoryType(forIdentifier: .sleepAnalysis),
            HKObjectType.workoutType()
        ].compactMap { $0 })

        let writeTypes: Set<HKSampleType> = Set([
            HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed),
            HKQuantityType.quantityType(forIdentifier: .dietaryProtein),
            HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates),
            HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal),
            HKQuantityType.quantityType(forIdentifier: .dietaryWater),
            HKObjectType.workoutType()
        ].compactMap { $0 })

        do {
            try await healthStore.requestAuthorization(toShare: writeTypes, read: readTypes)
            isAuthorized = true
            await refreshLatestBiometrics()
        } catch {
            authorizationError = error.localizedDescription
        }
        #else
        isAuthorized = true
        lastSyncDate = Date()
        #endif
    }

    public func refreshLatestBiometrics() async {
        #if canImport(HealthKit)
        async let hrv = fetchLatestQuantity(.heartRateVariabilitySDNN, unit: HKUnit.secondUnit(with: .milli))
        async let rhr = fetchLatestQuantity(.restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()))
        async let activeCal = fetchTodayCumulative(.activeEnergyBurned, unit: .kilocalorie())
        async let vo2 = fetchLatestQuantity(.vo2Max, unit: HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute())))
        async let resp = fetchLatestQuantity(.respiratoryRate, unit: HKUnit.count().unitDivided(by: .minute()))
        async let sleep = fetchLastNightSleepSummary()

        let (hrvVal, rhrVal, calVal, vo2Val, respVal, sleepVal) = await (hrv, rhr, activeCal, vo2, resp, sleep)

        let derivedStrain = min(21.0, max(4.0, (calVal ?? 650) / 85.0))
        latestSnapshot = BiometricSnapshot(
            date: Date(),
            source: .appleHealth,
            hrvMs: hrvVal ?? 68.0,
            restingHeartRateBpm: rhrVal ?? 52.0,
            sleepHours: sleepVal.totalHours,
            restorativeSleepPercent: sleepVal.restorativePercent,
            vo2Max: vo2Val ?? 51.5,
            activeCalories: calVal ?? 780.0,
            dailyStrain: derivedStrain,
            respiratoryRate: respVal ?? 14.2
        )
        lastSyncDate = Date()
        #endif
    }

    /// Logs macronutrients directly back into Apple Health so Marines have one unified health record.
    public func logMealToHealthKit(_ meal: MealEntry) async {
        #if canImport(HealthKit)
        guard isAuthorized else { return }
        let now = meal.loggedAt
        var samples: [HKQuantitySample] = []

        if let energyType = HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed) {
            samples.append(HKQuantitySample(type: energyType, quantity: HKQuantity(unit: .kilocalorie(), doubleValue: Double(meal.calories)), start: now, end: now))
        }
        if let proteinType = HKQuantityType.quantityType(forIdentifier: .dietaryProtein) {
            samples.append(HKQuantitySample(type: proteinType, quantity: HKQuantity(unit: .gram(), doubleValue: Double(meal.proteinGrams)), start: now, end: now))
        }
        if let carbType = HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates) {
            samples.append(HKQuantitySample(type: carbType, quantity: HKQuantity(unit: .gram(), doubleValue: Double(meal.carbsGrams)), start: now, end: now))
        }
        if let fatType = HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal) {
            samples.append(HKQuantitySample(type: fatType, quantity: HKQuantity(unit: .gram(), doubleValue: Double(meal.fatGrams)), start: now, end: now))
        }

        try? await healthStore.save(samples)
        #endif
    }

    #if canImport(HealthKit)
    private func fetchLatestQuantity(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let sampleType = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sampleType, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    private func fetchTodayCumulative(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: quantityType, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                let value = stats?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    private func fetchLastNightSleepSummary() async -> (totalHours: Double, restorativePercent: Double) {
        guard let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            return (7.4, 38.0)
        }
        let yesterday = Calendar.current.date(byAdding: .hour, value: -18, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: yesterday, end: Date(), options: [])
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                guard let categorySamples = samples as? [HKCategorySample], !categorySamples.isEmpty else {
                    continuation.resume(returning: (7.4, 38.0))
                    return
                }
                var asleepSeconds: TimeInterval = 0
                var restorativeSeconds: TimeInterval = 0
                for s in categorySamples {
                    let duration = s.endDate.timeIntervalSince(s.startDate)
                    switch s.value {
                    case HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                         HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                        asleepSeconds += duration
                    case HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                         HKCategoryValueSleepAnalysis.asleepREM.rawValue:
                        asleepSeconds += duration
                        restorativeSeconds += duration
                    default:
                        break
                    }
                }
                let hours = max(0.0, asleepSeconds / 3600.0)
                let restorativePct = asleepSeconds > 0 ? (restorativeSeconds / asleepSeconds) * 100.0 : 35.0
                continuation.resume(returning: (hours > 0 ? hours : 7.4, restorativePct))
            }
            healthStore.execute(query)
        }
    }

    /// Reads all HealthKit workouts over the trailing 7-day rolling window and maps them to ActivityModality
    /// while intentionally discarding any HKWorkoutRoute / GPS metadata for OPSEC.
    public func fetchRolling7DayWorkouts() async -> [WorkoutLogEntry] {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: .workoutType(), predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                guard let workouts = samples as? [HKWorkout] else {
                    continuation.resume(returning: [])
                    return
                }
                let mapped: [WorkoutLogEntry] = workouts.map { wk in
                    let modality = Self.mapModality(wk.workoutActivityType)
                    let mins = max(1, Int((wk.duration / 60.0).rounded()))
                    let cals = Int((wk.totalEnergyBurned?.doubleValue(for: .kilocalorie()) ?? Double(mins) * 8.0).rounded())
                    let distMiles = wk.totalDistance.map { $0.doubleValue(for: .mile()) }
                    return WorkoutLogEntry(
                        date: wk.endDate,
                        modality: modality,
                        title: modality.rawValue,
                        durationMinutes: mins,
                        activeCalories: cals,
                        distanceMiles: distMiles,
                        source: .appleHealth
                    )
                }
                continuation.resume(returning: mapped)
            }
            healthStore.execute(query)
        }
    }

    private static func mapModality(_ type: HKWorkoutActivityType) -> ActivityModality {
        switch type {
        case .running: return .running
        case .hiking: return .rucking
        case .swimming: return .swimming
        case .rowing: return .rowing
        case .traditionalStrengthTraining, .functionalStrengthTraining: return .weightlifting
        case .cycling: return .cycling
        case .yoga, .mindAndBody, .flexibility: return .yoga
        default: return .hiit
        }
    }
    #endif
}
