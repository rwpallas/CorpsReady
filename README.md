# SENTINEL — Sleep, Endurance, Nutrition, and Training Intelligence Network for Enhanced Longevity

**SENTINEL** is an offline-first, OPSEC-safe iOS 17+ / watchOS 10+ application, installable iPhone PWA, and lightweight OAuth2 wearable connector backend built for service members across all six U.S. military branches (**Marine Corps, Army, Navy, Air Force, Space Force, and Coast Guard**).

> **Advisory & Legal Notice:** SENTINEL is an independent, unofficial informational and advisory tool only. It does **NOT** provide medical advice, diagnosis, or treatment, and is **NOT** affiliated with, endorsed by, or sponsored by the Department of Defense (DoD), Department of Homeland Security (DHS), or any U.S. military service branch. Official fitness and body composition scores of record always come from your command.

## Key Capabilities

1. **6-Branch Service Selector & Official Age/Gender-Capped Fitness Standards**
   - **U.S. Marine Corps (`usmc`)**: PFT & CFT (`MCO 6100.13A w/ Admin CH-5`, 8 age brackets, 300/300) + USMC BCP (`MCO 6110.3A`).
   - **U.S. Army (`army`)**: Army Fitness Test (`AFT • Army Directive 2025-06`, 10 age brackets, 500 pts across 3RM Deadlift, Hand-Release Push-Ups, Sprint-Drag-Carry, Forearm Plank, 2-Mile Run) + `AR 600-9`.
   - **U.S. Navy (`navy`)**: Navy PRT (`Guide-5A`, 11 age brackets, 2-Min Push-Ups, Forearm Plank, 1.5-Mile Run) + Navy BCA (WHtR).
   - **U.S. Air Force (`airForce`)**: Air Force PFRA (`AFMAN 36-2905`, 9 age brackets, 2-Mile Run 50 pts + WHtR 20 pts + 1-Min Push-Ups 15 pts + Forearm Plank 15 pts = 100 pts).
   - **U.S. Space Force (`spaceForce`)**: Space Force HPA (`SPFMAN 36-2905`, 9 age brackets, 2-Mile Run 60 pts + 1-Min Push-Ups 20 pts + Forearm Plank 20 pts = 100 pts; WHtR < 0.55 tracked separately).
   - **U.S. Coast Guard (`coastGuard`)**: Coast Guard PFT (`COMDTINST 6100.1`, 11 age brackets, 1-Min Push-Ups, Forearm Plank, 1.5-Mile Run, Eval Mark 4–7) + `COMDTINST 1020.8I`.
   - Every event slider/stepper automatically caps and clamps to the user's exact age- and sex-bracket maximums so targets are never artificially inflated.
2. **Real-Time Biometric Readiness & Rolling 7-Day Activity Analytics**
   - Computes composite Readiness (0–99), HRV delta vs. 14-day baseline, ACWR overreaching protection, and auto-deload recommendations.
   - Aggregates a rolling 7-day physical activity window broken down across 8 modalities (Running, Rucking, Weightlifting, Swimming, Rowing, Cycling, Yoga/Mobility, HIIT).
3. **Hybrid COTS Wearable Integration (OPSEC-Safe)**
   - On-device **Apple HealthKit** + Apple Watch companion (`CorpsReadyWatchApp.swift`) work 100% offline.
   - OAuth2 PKCE backend connector for **WHOOP, Garmin, Oura, Strava, and COROS** with recursive GPS/polyline stripping.
4. **Dynamic Macronutrients & 3-Mode Camera Meal Scanner**
   - Auto-adjusts daily calories, protein, carbs, fat, hydration, and sodium from anthropometrics, mission goal, and wearable active burn.
   - **Plate Photo** (EXIF/GPS stripped on-device via canvas/UIImage re-encode), **Offline Nutrition Label OCR** (Apple Vision / regex parser), and **UPC Barcode Lookup** (offline military/commissary cache + Open Food Facts).
5. **Individualized Training Plans & Endurance Goals**
   - Service Fitness Test Peak, 15-Mile Heavy Pack Hike, Marathon, 50K Ultramarathon, Ironman / 70.3, Body Comp / WHtR Recomp, and Custom Manual Goals.
   - Individualized constraints: daily time cap, rest days/week, full mobility day, weekend long-session toggle, equipment access, joint guardrails, and individualized target fitness test scores.
6. **4-Domain Total Force Wellness & Tactical Box Breathing**
   - Curated offline guides across Physical, Mental, Social, and Spiritual domains + interactive 4-4-4-4 Box Breathing pacer + 988 Press 1 crisis resources.

## Live iPhone Web App (GitHub Pages)

Open on iPhone Safari and tap **Share → Add to Home Screen**:
`https://rwpallas.github.io/CorpsReady/`

## Repository Layout

```text
CorpsReady/
├── docs/                            # Live iPhone PWA (GitHub Pages)
├── ios/
│   ├── project.yml                  # XcodeGen spec (SENTINEL + SENTINELWatch)
│   ├── CorpsReadyApp/               # SwiftUI iOS 17+ App
│   └── CorpsReadyWatch/             # watchOS 10+ Offline Companion
└── backend/                         # Node 22 TypeScript OAuth2 Wearable & Analytics API
    └── tests/corpsready.test.ts     # Automated test suite (11 tests)
```

## Running Locally

### Backend & Tests
```bash
cd backend
npm test
npm start
```

### iOS / watchOS (macOS + Xcode 15.4+)
```bash
cd ios
xcodegen generate
open SENTINEL.xcodeproj
```
