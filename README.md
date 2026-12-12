# MARCH — Mobility, Agility, Resilience, Cognition, and Habits

**MARCH** is an offline-first, OPSEC-safe iOS 17+ / watchOS 10+ application, installable iPhone PWA, and lightweight OAuth2 wearable connector backend built for service members across all six U.S. military branches (**Marine Corps, Army, Navy, Air Force, Space Force, and Coast Guard**).

> **Advisory, Legal & Third-Party Trademarks Notice:** MARCH is an independent, unofficial informational and advisory tool only. It does **NOT** provide medical advice, diagnosis, or treatment, and is **NOT** affiliated with, endorsed by, or sponsored by the Department of Defense (DoD), Department of Homeland Security (DHS), or any U.S. military service branch. Official fitness and body composition scores of record always come from your command. Apple Watch, HealthKit, Garmin, WHOOP, Oura, Strava, COROS, Withings, and all other third-party product or service names are trademarks of their respective owners and are referenced solely to identify data compatibility; no affiliation or endorsement is implied.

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
3. **Hybrid COTS Wearable, Strength & Smart-Scale Integration (OPSEC-Safe)**
   - On-device **Apple HealthKit** + Apple Watch companion (`CorpsReadyWatchApp.swift`) work 100% offline.
   - OAuth2 PKCE backend connector + CSV/TCX/GPX/JSON import for **WHOOP, Garmin, Oura, Strava, COROS**, **Strength Logs** (sets, volume, Epley estimated 1RM), and **Withings Smart Scale** (weight, body fat %, muscle mass, WHtR trend) with recursive GPS/polyline stripping.
4. **Dynamic Macronutrients & 3-Mode Camera Meal Scanner**
   - Auto-adjusts daily calories, protein, carbs, fat, hydration, and sodium from anthropometrics, mission goal, and wearable active burn.
   - **Plate Photo** (EXIF/GPS stripped on-device via canvas/UIImage re-encode), **Offline Nutrition Label OCR** (Apple Vision / regex parser), and **UPC Barcode Lookup** (offline military/commissary cache + Open Food Facts).
5. **Multi-Week Periodized Blocks & Individualized Training Plans**
   - Anchors a **Base → Build → Peak → Taper** countdown calendar to any target test or race date with automatic 4th-week deload microcycles and clickable week inspection.
   - Supports Service Fitness Test Peak, 15-Mile Heavy Pack Hike, Marathon, 50K Ultramarathon, Long-Course Triathlon (140.6 / 70.3), Special Operations Selection Prep, Body Comp / WHtR Recomp, and Custom Manual Goals with individualized time caps, rest days, mobility days, equipment access, and joint guardrails.
6. **Voice/Text Quick Check-In & Longitudinal Brain Memory (100% On-Device)**
   - Speak or type natural-language workouts, RPE, soreness, meals, and hydration with automatic OPSEC redaction of GPS/MGRS coordinates and unit IDs.
   - **MARCH Brain** synthesizes 30-day & 90-day local memory into readiness trajectories, recurring soreness guardrail alerts, sleep-debt cluster warnings, and exportable JSON backups.
7. **4-Domain Total Force Wellness & Tactical Box Breathing**
   - Curated offline guides across Physical, Mental, Social, and Spiritual domains + interactive 4-4-4-4 Box Breathing pacer + 988 Press 1 crisis resources.

## Live iPhone Web App & Public Overview (GitHub Pages)

- **Public Front-Door Overview:** `https://rwpallas.github.io/CorpsReady/overview.html`
- **Live iPhone Web App (Share → Add to Home Screen):** `https://rwpallas.github.io/CorpsReady/`

## Repository Layout

```text
CorpsReady/
├── docs/
│   ├── index.html                   # Live iPhone PWA (GitHub Pages)
│   ├── overview.html                # Public Front-Door Showcase & Live Parser Demo
│   └── manifest.json
├── ios/
│   ├── project.yml                  # XcodeGen spec (MARCH + MARCHWatch)
│   ├── CorpsReadyApp/               # SwiftUI iOS 17+ App
│   └── CorpsReadyWatch/             # watchOS 10+ Offline Companion
└── backend/                         # Node 22 TypeScript OAuth2 Wearable & Intelligence API
    ├── src/intelligence/            # OPSEC Check-In NLP & Longitudinal Brain Memory
    └── tests/corpsready.test.ts     # Automated test suite (21 tests)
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
open MARCH.xcodeproj
```
