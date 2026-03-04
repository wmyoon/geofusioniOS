# GeoFusionIOS

A SwiftUI iOS 17+ geography quiz app with two scopes:
- World Countries
- China Provinces (PRC ADM1)

## Build and Run
1. Open `/Users/wmy/Documents/iOS GeoFusion/GeoFusionIOS.xcodeproj` in Xcode 26+.
2. Select the `GeoFusionIOS` scheme.
3. Pick an iPhone or iPad simulator (iOS 17+).
4. Run.

## Project Structure (MVVM)
- `GeoFusionIOS/Models`: domain models and progress types.
- `GeoFusionIOS/Services`: registry loading/normalization + persistence.
- `GeoFusionIOS/Quiz`: deterministic PRNG, round engine, scoring + hints.
- `GeoFusionIOS/Utilities`: string normalization, Levenshtein, number parsing, geometry math.
- `GeoFusionIOS/ViewModels`: app state and quiz workflow.
- `GeoFusionIOS/Views`: quiz UI, maps, side panels, stats/capitals/map panels.
- `GeoFusionIOSTests`: XCTest unit tests for scoring, alias handling, and round generation constraints.

## Registry Paths and Overrides
Default bundled paths:
- World: `/data/country-registry.json`
- China: `/data/prc-province-registry.json`

Fallback bundled sample paths:
- `/data/sample-country-registry.json`
- `/data/sample-prc-province-registry.json`

To swap source paths/URLs, edit constants in:
- `/Users/wmy/Documents/iOS GeoFusion/GeoFusionIOS/Services/AppConfig.swift`

Use:
- `worldRegistryOverride`
- `chinaRegistryOverride`

Supported override formats:
- Absolute or relative local file paths
- Remote HTTP/HTTPS URLs

If the primary source fails, the loader automatically falls back to bundled sample registries.

## TestFlight / App Store Archive
1. In Xcode, choose `Any iOS Device (arm64)`.
2. Product -> Archive.
3. In Organizer, Validate App.
4. Distribute App -> App Store Connect -> Upload.
5. In App Store Connect, assign build to TestFlight or App Store release.

## Assumptions
- The bundled world registry is a development subset of countries, but boundaries for included units are full-detail (not downsampled in-app).
- The bundled China registry contains full PRC ADM1 provincial-level units with full-detail boundaries.
- If a metric input cannot be parsed, submission is blocked with inline validation.
- Outline/capital “correctness” follows exact alias matching only; similarity tiers can still earn partial score.

## Feature Parity Checklist
- [x] iOS 17+ SwiftUI-only app with iPhone/iPad responsive layout.
- [x] MVVM split across Models/Services/Quiz/Utilities/ViewModels/Views.
- [x] Required core models, including `chineseName` dimension and full progress buckets.
- [x] Two-scope registry loading + normalization + filtering + sorting + fallback.
- [x] Deterministic `mulberry32` PRNG with specified seed offsets.
- [x] Scope-specific round composition and anti-repeat unit selection rules.
- [x] Full question UX: outline/location/capital/population/area/chineseName.
- [x] Hint system with fixed penalty and dimension-specific hint text.
- [x] Scoring rules for text similarity, numeric error tiers, and location distance logic.
- [x] String normalization + Levenshtein similarity + human number parsing (including 万/亿).
- [x] Polygon/MultiPolygon geometry handling with holes and antimeridian-aware checks.
- [x] Map interactions, boundary highlights, graticules, markers, and read-only China labels.
- [x] China side panels: map, capitals, sortable stats with reference date summary.
- [x] Persistent progress in one UserDefaults key (`geo-fusion-progress-v1`).
- [x] Data-note side panel and selective population/area metric hiding rules.
- [x] XCTest coverage for required scoring, aliases, anti-repeat, and chineseName option rules.
