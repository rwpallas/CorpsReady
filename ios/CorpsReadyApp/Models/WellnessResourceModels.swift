import Foundation

/// Total Force four-domain wellness framework (Physical, Mental, Social, Spiritual).
public enum WellnessDomain: String, Codable, CaseIterable, Identifiable {
    case physical = "Physical"
    case mental = "Mental"
    case social = "Social"
    case spiritual = "Spiritual"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .physical: return "figure.strengthtraining.traditional"
        case .mental: return "brain.head.profile"
        case .social: return "person.3.fill"
        case .spiritual: return "flame.fill"
        }
    }
}

public struct WellnessResource: Identifiable, Codable {
    public let id: UUID
    public let domain: WellnessDomain
    public let title: String
    public let summary: String
    public let actionableProtocol: [String]
    public let authorityTag: String
    public let readMinutes: Int
    public let availableOffline: Bool

    public init(
        id: UUID = UUID(),
        domain: WellnessDomain,
        title: String,
        summary: String,
        actionableProtocol: [String],
        authorityTag: String,
        readMinutes: Int,
        availableOffline: Bool = true
    ) {
        self.id = id
        self.domain = domain
        self.title = title
        self.summary = summary
        self.actionableProtocol = actionableProtocol
        self.authorityTag = authorityTag
        self.readMinutes = readMinutes
        self.availableOffline = availableOffline
    }

    public static let offlineLibrary: [WellnessResource] = [
        // PHYSICAL
        WellnessResource(
            domain: .physical,
            title: "Progressive Load Carriage: 15-Mile Heavy Pack Protocol",
            summary: "Prevent tibial stress fractures and lumbar fatigue by capping pack load jumps at 10% per week and separating heavy rucks from speed intervals.",
            actionableProtocol: [
                "Pack heavy items high and tight against upper thoracic spine.",
                "Maintain 15:00/mi forced-march cadence with short, quick strides — avoid overstriding.",
                "Fuel 45–60g fast carbs + 500–750mg sodium every hour beyond 75 minutes.",
                "Pre-tape hot spots with Leukotape and change into dry merino socks at mile 8."
            ],
            authorityTag: "Total Force Longevity",
            readMinutes: 4
        ),
        WellnessResource(
            domain: .physical,
            title: "Operation Supplement Safety (OPSS) Verification",
            summary: "Protect your career and readiness by verifying every pre-workout, protein, and recovery supplement against DoD prohibited substance lists.",
            actionableProtocol: [
                "Look for NSF Certified for Sport or Informed-Sport third-party seals.",
                "Avoid proprietary blends and unverified stimulants.",
                "Cross-check ingredients on OPSS.org before purchase."
            ],
            authorityTag: "DoD OPSS",
            readMinutes: 3
        ),
        // MENTAL
        WellnessResource(
            domain: .mental,
            title: "Tactical Box Breathing & Physiological Sigh",
            summary: "Down-regulate sympathetic nervous system arousal before ranges, boards, or sleep in high-tempo environments.",
            actionableProtocol: [
                "Box Breathing: 4s inhale -> 4s hold -> 4s exhale -> 4s hold for 4–6 cycles.",
                "Physiological Sigh: Two quick nasal inhales (top off lungs) followed by one long slow exhale.",
                "Use 5 minutes post-watch to drop resting HR before sleep."
            ],
            authorityTag: "USMC OSCAR",
            readMinutes: 2
        ),
        WellnessResource(
            domain: .mental,
            title: "Confidential Support: 988 Press 1 & Military OneSource",
            summary: "24/7 confidential mental health, non-medical counseling, and financial/operational stress coaching for Marines and families.",
            actionableProtocol: [
                "Veterans & Military Crisis Line: Dial 988 then Press 1 (or text 838255).",
                "Military OneSource: 1-800-342-9647 — 12 free confidential sessions per issue.",
                "Unit OSCAR Mentors & MFLCs provide walk-in non-medical support."
            ],
            authorityTag: "MCCS / DoD",
            readMinutes: 2
        ),
        // SOCIAL
        WellnessResource(
            domain: .social,
            title: "Fireteam Cohesion & Operational Communication",
            summary: "Strong peer bonds are one of the highest-impact protective factors against burnout and operational stress.",
            actionableProtocol: [
                "Conduct weekly 5-minute check-ins with junior Marines beyond tasking.",
                "Train together: shared physical adversity builds durable trust.",
                "Schedule intentional family connection blocks before FTX or deployment workups."
            ],
            authorityTag: "Total Force Cohesion",
            readMinutes: 3
        ),
        WellnessResource(
            domain: .social,
            title: "Marine & Family Readiness Programs (MCCS)",
            summary: "Resources for spouse support, relocation readiness, parenting under deployment tempo, and barracks community events.",
            actionableProtocol: [
                "Connect with your Unit Readiness Coordinator (URC) prior to deployment.",
                "Utilize Single Marine Program (SMP) for recreation and volunteer leadership."
            ],
            authorityTag: "MCCS",
            readMinutes: 3
        ),
        // SPIRITUAL
        WellnessResource(
            domain: .spiritual,
            title: "Core Values Anchoring & Moral Resilience",
            summary: "Spiritual fitness in the Corps encompasses purpose, inner strength, ethical clarity, and alignment with Honor, Courage, and Commitment — religious or non-religious.",
            actionableProtocol: [
                "Take 3 minutes each evening to write one win, one lesson, and one thing you are grateful for.",
                "Revisit your personal 'Why' before hard training blocks or high-stress periods.",
                "Debrief morally complex moments with a trusted mentor or Chaplain."
            ],
            authorityTag: "MCO 6100.14",
            readMinutes: 3
        ),
        WellnessResource(
            domain: .spiritual,
            title: "Navy Chaplain Corps — 100% Privileged Confidentiality",
            summary: "Chaplains provide completely confidential counsel to every Marine of any faith or no faith, with zero mandatory reporting to command.",
            actionableProtocol: [
                "Reach out to your battalion or installation Chaplain for zero-record counseling.",
                "Explore CREDO retreats for personal renewal and marriage/relationship enrichment."
            ],
            authorityTag: "USN Chaplain Corps",
            readMinutes: 2
        )
    ]
}
