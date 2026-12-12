# ATHENA — Adaptive Tactical Human Endurance and Nutritional Analytics

**ATHENA** is an offline-first, OPSEC-safe iOS 17+ / watchOS 10+ application, installable iPhone PWA, and lightweight OAuth2 wearable connector backend engineered specifically for U.S. Marines.

## Core Capabilities

1. **Anthropometrics & USMC BCP Verification** (`MarineProfile.swift`, `ProfileBCPView.swift`)
   - Age, height, weight, biological sex, optional body fat %, and operational tempo (Garrison, Field/FTX, High OPTEMPO).
   - Built-in MCO 6110.3A height-weight tables, +1% BF allowance for 250+ PFT/CFT, and automatic **285+ PFT & CFT BCP exemption** logic.
   - Mifflin-St Jeor BMR and tempo-adjusted baseline TDEE.
2. **Hybrid COTS Wearable & Apple Ecosystem Sync** (`HealthKitManager.swift`, `WearableConnectorService.swift`, `backend/src/providers/registry.ts`)
   - **On-Device Primary**: Apple HealthKit & Apple Watch companion app (`CorpsReadyWatchApp.swift`) work 100% offline.
   - **Direct OAuth2 PKCE Connectors**: WHOOP, Garmin Connect, Oura Ring, Strava, and COROS.
   - **OPSEC by Default**: `OPSECSanitizer` (both Swift & Node/TS) recursively strips GPS coordinates (`start_latlng`, `end_latlng`, `summary_polyline`, `map`, `gps`, `unit_uic`, `base_name`) prior to storage.
3. **Dynamic Macronutrient & Field Nutrition Tracker** (`NutritionEngine.swift`, `NutritionTrackerView.swift`)
   - Real-time calorie, protein, carbohydrate, fat, hydration (oz), and sodium (mg) budgets calibrated to anthropometrics, BCP margin, active mission goal, and live wearable strain.
   - Quick-log Chow Hall / DFAC, MRE, and intra-ruck fueling presets + Apple Health nutrition write-back.
4. **Tailored Training & Nutrition Plans** (`TrainingPlanGenerator.swift`, `TrainingPlansView.swift`)
   - Interactive USMC **PFT** (Pull-ups, Plank, 3-Mile Run) & **CFT** (880 yd MTC, 30 lb Ammo Can Lifts, MUF) score calculators.
   - Periodized plans for PFT 300, CFT 300, **15-Mile Heavy Pack Hike (65 lb)**, Marathon, Ironman/70.3, Recon/MARSOC Selection, and BCP Lean Cut.
   - **Auto-Regulation**: Automatically scales training volume/intensity by 30% when real-time biometric readiness drops below 55.
5. **Real-Time Biometric Readiness Analytics** (`ReadinessAnalyticsEngine.swift`, `ReadinessDashboardView.swift`)
   - Unified 0–100 Readiness Score combining 14-day HRV baseline delta, Resting HR delta, Sleep duration & restorative %, and **Acute:Chronic Workload Ratio (ACWR)** injury guardrails.
6. **Marine Corps Total Fitness (MCTF) 4-Domain Hub** (`WellnessResourceModels.swift`, `WellnessResourcesView.swift`)
   - Offline-cached guides across **Physical, Mental, Social, and Spiritual** domains (MCO 6100.14), including OPSS supplement verification, 988 Press 1 / Military OneSource, Navy Chaplain Corps 100% privileged confidentiality, and a tactical 4-4-4-4 Box Breathing tool.

---

## Project Layout

```text
CorpsReady/
├── ios/
│   ├── project.yml                  # XcodeGen specification (iOS 17 + watchOS 10)
│   ├── CorpsReadyApp/               # SwiftUI iOS App (Models, Services, Views, Theme)
│   └── CorpsReadyWatch/             # watchOS Offline Ruck & Readiness Companion
└── backend/
    ├── package.json                 # Node 22 native TypeScript (zero heavy deps)
    ├── .env.example                 # Wearable OAuth2 client ID/secret template
    ├── src/
    │   ├── server.ts                # OAuth2 PKCE + OPSEC normalization HTTP API
    │   ├── opsec/sanitizer.ts       # Recursive GPS & location metadata stripper
    │   ├── providers/registry.ts    # WHOOP, Garmin, Oura, Strava, COROS adapters
    │   └── analytics/readiness.ts   # Shared USMC BCP & Readiness verification engine
    └── tests/corpsready.test.ts     # Automated test suite
```

---

## Opening the iOS + watchOS Project in Xcode (macOS)

1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) on your Mac:
   ```bash
   brew install xcodegen
   ```
2. Generate and open `CorpsReady.xcodeproj`:
   ```bash
   cd CorpsReady/ios
   xcodegen generate
   open CorpsReady.xcodeproj
   ```
3. In Xcode, select your Apple Developer Team under **Signing & Capabilities** for both `CorpsReady` and `CorpsReadyWatch`, then run on an iOS 17+ Simulator or physical iPhone + Apple Watch.

---

## Running the OAuth2 Wearable Connector Backend

Requires Node.js `>= 22.6.0`:

```bash
cd CorpsReady/backend
cp .env.example .env
npm test       # Runs OPSEC, OAuth2 PKCE, USMC BCP, and Readiness unit tests
npm start      # Starts connector API on http://localhost:8787
```

### Registering Production COTS Wearable OAuth Apps
When moving from sandbox mode to live wearable APIs, register redirect URIs (`https://<your-domain>/api/v1/oauth/<provider>/callback`) at:
- **WHOOP**: `developer.whoop.com`
- **Garmin Health API**: `developer.garmin.com` (requires business/program approval)
- **Oura Cloud V2**: `cloud.ouraring.com/oauth/applications`
- **Strava V3**: `www.strava.com/settings/api`
- **COROS Open API**: Contact COROS API partner program
