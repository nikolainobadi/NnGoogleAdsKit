# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.9.3] - 2026-12-30

### Fixed
- Load and show an ad as soon as the tracking alert is answered, whichever answer is given, instead of waiting for the next login or return to the foreground
- Show no second ad when a login or a return to the foreground happens while an ad is already on screen
- Load an ad again on the next login or return to the foreground after one fails to load, instead of showing no more ads until the app restarts
- Tap the first matching button in `handleAdTrackingAlert` when iOS lists the tracking alert's button twice, instead of failing the UI test
- Close test ads that say "Skip ad" as well as "Continue to app" in `handleAdTrackingAlert`, instead of failing the UI test

## [0.9.2] - 2026-11-28

### Changed
- Rename the published API-reference plugin and skill from `NnGoogleAdsKit` to `nn-google-ads-kit`, now located in `Skills/nn-google-ads-kit`. Use `nn-google-ads-kit` when referencing the plugin or invoking the skill (breaking)

## [0.9.1] - 2026-11-11

### Added
- Add an API-reference skill in `Skills/NnGoogleAdsKit` covering SwiftUI app open ads integration, debug logging, and UI test helpers

## [0.9.0] - 2026-06-06

### Added
- Add `debugEnabled` parameter to `withAppOpenAds` for opt-in console logging of the ad lifecycle (SDK initialization, login threshold checks, tracking authorization, ad loading, presentation, dismissal, and failure paths), prefixed with `[NnGoogleAdsKit]`. Defaults to `false`, keeping ad display silent unless explicitly enabled

## [0.8.0] - 2026-04-12

### Added
- Add `NnGoogleAdsUITestHelpers` library with `XCUIApplication.handleAdTrackingAlert` for dismissing App Tracking Transparency alerts and ad-gated screens in UI tests
- Add `TrackingAlertResponse` enum for choosing tracking permission behavior in UI tests
- Add configurable timeouts for tracking alert and continue button in `handleAdTrackingAlert`

## [0.7.2] - 2026-02-03

### Changed
- Update NnTestKit dependency from 1.0.0 to 2.0.0
- Migrate test infrastructure to `@LeakTracked` macro (replacing deprecated `TrackingMemoryLeaks`)

## [0.7.1] - 2025-05-12

### Changed
- Update .gitignore

## [0.7.0] - 2025-04-25

### Added
- Unit tests for `AppOpenAdsENV`, `FullScreenAdInfo`, and `Request`
- `GoogleAdsManager` replacing `SharedGoogleAdsManager`
- `PostInitialLoginActionViewModifier` replacing `InitialLoginViewModifier`
- CI workflow (`ci.yml`)
- Test plan for accurate coverage reporting

### Changed
- Update to Swift 6 strict concurrency
- Update Google Mobile Ads SDK to 12.0.0
- Refactor `AppOpenAdsENV` for Sendable conformance

### Removed
- `SharedGoogleAdsManager`
- `InitialLoginViewModifier`

## [0.6.0] - 2024-11-05

### Added
- `LoginAdThresholdKey` environment key for configurable ad thresholds

### Changed
- Move `canShowAds` from delegate to view modifier parameter
- Remove internal `AppStorage` calls for improved testability

### Removed
- `canShowAds` from `AdDelegate` protocol

## [0.5.0] - 2024-11-01

### Added
- Initial release
- `AppOpenAdsENV` for managing app open ad lifecycle
- `AppOpenAdsViewModifier` for SwiftUI integration
- `AdDelegate` protocol
- `FullScreenAdInfo` model

[Unreleased]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/0.9.3...HEAD
[0.9.3]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/0.9.2...0.9.3
[0.9.2]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/0.9.1...0.9.2
[0.9.1]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/0.9.0...0.9.1
[0.9.0]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/0.7.2...v0.8.0
[0.7.2]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/v0.7.1...0.7.2
[0.7.1]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/nikolainobadi/NnGoogleAdsKit/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/nikolainobadi/NnGoogleAdsKit/releases/tag/v0.5.0
