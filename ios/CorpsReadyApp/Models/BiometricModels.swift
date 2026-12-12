import Foundation

public enum WearableProvider: String, Codable, CaseIterable, Identifiable {
    case appleHealth = "Apple Health / Watch"
    case whoop = "WHOOP"
    case garmin = "Garmin Connect"
    case oura = "Oura Ring"
    case strava = "Strava"
    case coros = "COROS"
    case strength = "Strength"
    case withings = "Withings / Smart Scale"

    public var id: String { rawValue }

    public var syncTransport: String {
        switch self {
        case .appleHealth: return "On-Device HealthKit"
        case .strength: return "CSV Export / Local Parser"
        case .withings: return "CSV / HealthKit Body Mass"
        case .whoop, .garmin, .oura, .strava, .coros: return "OAuth2 PKCE Connector"
        }
    }

    public var primaryMetrics: [String] {
        switch self {
        case .appleHealth: return ["HRV", "RHR", "Sleep", "VO2 Max", "Workouts", "Macros", "Body Mass"]
        case .whoop: return ["Recovery", "Strain", "HRV", "Sleep Performance"]
        case .garmin: return ["Energy Reserve", "Training Readiness", "VO2 Max", "Ruck/Run"]
        case .oura: return ["Readiness", "HRV Balance", "Sleep Stages", "Temp Delta"]
        case .strava: return ["Runs", "Rucks", "Rides", "Pace (GPS Stripped)"]
        case .coros: return ["Training Load", "Base Fitness", "Fatigue", "Threshold Pace"]
        case .strength: return ["Lifting Sets", "Volume (lb)", "Estimated 1RM", "RPE"]
        case .withings: return ["Weight (lb)", "Body Fat %", "Muscle Mass", "WHtR Trend"]
        }
    }

    public var oauthSlug: String {
        switch self {
        case .appleHealth: return "apple_health"
        case .whoop: return "whoop"
        case .garmin: return "garmin"
        case .oura: return "oura"
        case .strava: return "strava"
        case .coros: return "coros"
        case .strength: return "strength"
        case .withings: return "withings"
        }
    }
}

public struct StrengthLiftMetric: Identifiable, Codable {
    public var id: String { exercise }
    public let exercise: String
    public let bestWeightLbs: Double
    public let bestReps: Int
    public let estimated1RM: Int
    public let sets: Int

    public init(exercise: String, bestWeightLbs: Double, bestReps: Int, estimated1RM: Int, sets: Int) {
        self.exercise = exercise
        self.bestWeightLbs = bestWeightLbs
        self.bestReps = bestReps
        self.estimated1RM = estimated1RM
        self.sets = sets
    }
}

public struct StrengthSessionSummary: Codable {
    public let sessionTitle: String
    public let totalSets: Int
    public let totalVolumeLbs: Int
    public let avgRpe: Double?
    public let topLifts: [StrengthLiftMetric]
    public let updatedAt: Date

    public init(sessionTitle: String, totalSets: Int, totalVolumeLbs: Int, avgRpe: Double?, topLifts: [StrengthLiftMetric], updatedAt: Date = Date()) {
        self.sessionTitle = sessionTitle
        self.totalSets = totalSets
        self.totalVolumeLbs = totalVolumeLbs
        self.avgRpe = avgRpe
        self.topLifts = topLifts
        self.updatedAt = updatedAt
    }
}

public struct SmartScaleWeighIn: Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let weightLbs: Double
    public let bodyFatPercent: Double?
    public let muscleMassLbs: Double?
    public let waistInches: Double?

    public init(id: UUID = UUID(), date: Date = Date(), weightLbs: Double, bodyFatPercent: Double? = nil, muscleMassLbs: Double? = nil, waistInches: Double? = nil) {
        self.id = id
        self.date = date
        self.weightLbs = weightLbs
        self.bodyFatPercent = bodyFatPercent
        self.muscleMassLbs = muscleMassLbs
        self.waistInches = waistInches
    }
}

public struct WearableConnectionState: Identifiable, Codable {
    public var id: String { provider.rawValue }
    public let provider: WearableProvider
    public var isConnected: Bool
    public var lastSyncedAt: Date?
    public var opsecGPSStripped: Bool
    public var priorityRank: Int

    public init(
        provider: WearableProvider,
        isConnected: Bool = false,
        lastSyncedAt: Date? = nil,
        opsecGPSStripped: Bool = true,
        priorityRank: Int = 1
    ) {
        self.provider = provider
        self.isConnected = isConnected
        self.lastSyncedAt = lastSyncedAt
        self.opsecGPSStripped = opsecGPSStripped
        self.priorityRank = priorityRank
    }
}

/// Normalized daily biometric snapshot produced by merging Apple HealthKit + COTS wearables.
/// Note: Intentionally excludes GPS coordinates, route polylines, or geographic locations for OPSEC.
public struct BiometricSnapshot: Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let source: WearableProvider
    /// Wearable provider that specifically supplied the current sleep duration & stages.
    public let sleepSource: WearableProvider
    /// Heart Rate Variability (SDNN / rMSSD normalized in milliseconds).
    public let hrvMs: Double
    /// Resting Heart Rate (beats per minute).
    public let restingHeartRateBpm: Double
    /// Total sleep duration in hours.
    public let sleepHours: Double
    /// Combined REM + Deep sleep percentage (0...100).
    public let restorativeSleepPercent: Double
    /// Estimated VO2 Max (mL/kg/min).
    public let vo2Max: Double
    /// Active calories burned today.
    public let activeCalories: Double
    /// Normalized daily physiological strain (0...21 WHOOP-equivalent scale).
    public let dailyStrain: Double
    /// Respiratory rate during sleep (breaths/min).
    public let respiratoryRate: Double

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        source: WearableProvider,
        sleepSource: WearableProvider? = nil,
        hrvMs: Double,
        restingHeartRateBpm: Double,
        sleepHours: Double,
        restorativeSleepPercent: Double,
        vo2Max: Double,
        activeCalories: Double,
        dailyStrain: Double,
        respiratoryRate: Double = 14.5
    ) {
        self.id = id
        self.date = date
        self.source = source
        self.sleepSource = sleepSource ?? source
        self.hrvMs = hrvMs
        self.restingHeartRateBpm = restingHeartRateBpm
        self.sleepHours = sleepHours
        self.restorativeSleepPercent = restorativeSleepPercent
        self.vo2Max = vo2Max
        self.activeCalories = activeCalories
        self.dailyStrain = dailyStrain
        self.respiratoryRate = respiratoryRate
    }
}

public enum ReadinessBand: String, Codable {
    case peak = "PEAK OUTPUT"
    case operational = "OPERATIONAL"
    case recovery = "DELOAD / RECOVER"
}

public struct ReadinessAssessment: Codable {
    public let score: Int
    public let band: ReadinessBand
    public let hrvDeltaPercent: Double
    public let rhrDeltaBpm: Double
    public let acwr: Double
    public let acwrStatus: String
    public let coachingDirective: String
    public let recommendedIntensityAdjustment: Double // e.g., 1.0 = full, 0.75 = deload
}

/// Core training modalities tracked across a rolling 7-day window.
public enum ActivityModality: String, Codable, CaseIterable, Identifiable {
    case running = "Running"
    case rucking = "Rucking / Pack Hike"
    case weightlifting = "Weightlifting"
    case swimming = "Swimming"
    case rowing = "Rowing"
    case cycling = "Cycling"
    case yoga = "Yoga / Mobility"
    case hiit = "HIIT / CFT"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .running: return "figure.run"
        case .rucking: return "figure.hiking"
        case .weightlifting: return "dumbbell.fill"
        case .swimming: return "figure.pool.swim"
        case .rowing: return "figure.rower"
        case .cycling: return "figure.outdoor.cycle"
        case .yoga: return "figure.yoga"
        case .hiit: return "flame.fill"
        }
    }
}

/// Single physical activity session normalized from Apple HealthKit or COTS wearables (no GPS metadata).
public struct WorkoutLogEntry: Identifiable, Codable {
    public let id: UUID
    public let date: Date
    public let modality: ActivityModality
    public let title: String
    public let durationMinutes: Int
    public let activeCalories: Int
    public let distanceMiles: Double?
    public let source: WearableProvider

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        modality: ActivityModality,
        title: String,
        durationMinutes: Int,
        activeCalories: Int,
        distanceMiles: Double? = nil,
        source: WearableProvider = .appleHealth
    ) {
        self.id = id
        self.date = date
        self.modality = modality
        self.title = title
        self.durationMinutes = durationMinutes
        self.activeCalories = activeCalories
        self.distanceMiles = distanceMiles
        self.source = source
    }
}

public struct ModalityWeeklyBreakdown: Identifiable, Codable {
    public var id: String { modality.rawValue }
    public let modality: ActivityModality
    public let totalMinutes: Int
    public let sessionCount: Int
    public let activeCalories: Int
    public let totalDistanceMiles: Double
    public let sharePercent: Double
}

/// Rolling 7-day physical activity rollup across all logged/synced modalities.
public struct Rolling7DayActivitySummary: Codable {
    public let windowStart: Date
    public let windowEnd: Date
    public let totalMinutes: Int
    public let totalSessions: Int
    public let totalActiveCalories: Int
    public let activeDaysCount: Int
    public let modalityBreakdowns: [ModalityWeeklyBreakdown]
}

