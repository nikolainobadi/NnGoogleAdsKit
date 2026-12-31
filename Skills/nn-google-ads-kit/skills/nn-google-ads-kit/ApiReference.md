# NnGoogleAdsKit API Reference

SwiftUI integration for Google App Open Ads with login-count-gated display and ATT-aware ad requests.

---

## Protocol: AdDelegate

Delegate protocol for receiving app open ad lifecycle events. Only `adUnitId` is required — all callback methods have default no-op implementations.

```swift
public protocol AdDelegate {
    var adUnitId: String { get }
    func adDidDismiss()
    func adWillDismiss()
    func adDidRecordClick()
    func adDidRecordImpression()
    func adFailedToPresent(error: Error)
}
```

### Properties

| Property | Type | Description |
|----------|------|-------------|
| `adUnitId` | `String` | The Google Ads unit ID for app open ads. Ignored in DEBUG builds (test ID used instead) |

### Methods

| Method | Returns | Description |
|--------|---------|-------------|
| `adDidDismiss()` | `Void` | Called after the ad is dismissed. Default: no-op |
| `adWillDismiss()` | `Void` | Called before the ad dismisses. Default: no-op |
| `adDidRecordClick()` | `Void` | Called when the user taps the ad. Default: no-op |
| `adDidRecordImpression()` | `Void` | Called when the ad records an impression. Default: no-op |
| `adFailedToPresent(error:)` | `Void` | Called when ad presentation fails. A replacement ad begins loading immediately after this callback. Default: no-op |

### Usage Example

```swift
struct MyAdDelegate: AdDelegate {
    var adUnitId: String { "ca-app-pub-XXXXX/YYYYY" }

    func adDidRecordImpression() {
        analytics.trackAdImpression()
    }

    func adFailedToPresent(error: Error) {
        logger.error("Ad failed: \(error)")
    }
}
```

### Ad Lifecycle Flow

When an ad fails to present, the internal `AppOpenAdsENV` automatically spawns a background task to load a replacement ad. This means `adFailedToPresent(error:)` is followed by an implicit reload — you do not need to trigger a reload yourself.

The full callback sequence for a successful ad display is:
1. `adDidRecordImpression()` — ad appeared on screen
2. `adDidRecordClick()` — only if user tapped the ad
3. `adWillDismiss()` — ad is about to close
4. `adDidDismiss()` — ad has closed; `nextAd` is set to nil

---

## Extension: EnvironmentValues — loginAdThreshold

SwiftUI environment value controlling the minimum login count before ads are eligible to show.

```swift
public extension EnvironmentValues {
    var loginAdThreshold: Int { get set }  // default: 3
}
```

### Properties

| Property | Type | Description |
|----------|------|-------------|
| `loginAdThreshold` | `Int` | Minimum login count before ads display. Ads show when `loginCount > loginAdThreshold`. Default: `3` |

### Usage Example

```swift
ContentView()
    .loginAdThreshold(5)  // require 6+ logins before showing ads
```

---

## Extension: View — loginAdThreshold

Convenience modifier to set the login ad threshold in the SwiftUI environment.

```swift
public extension View {
    func loginAdThreshold(_ threshold: Int) -> some View
}
```

### Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `threshold` | `Int` | Minimum login count before ads appear (default: 3) |

### Usage Example

```swift
MainTabView()
    .loginAdThreshold(5)
    .withAppOpenAds(
        loginCount: $loginCount,
        isInitialLogin: $isInitialLogin,
        delegate: MyAdDelegate(),
        canShowAds: true
    )
```

---

## Extension: View — withAppOpenAds

Primary entry point for attaching app open ad display logic to a SwiftUI view hierarchy.

```swift
public extension View {
    func withAppOpenAds(
        loginCount: Binding<Int>,
        isInitialLogin: Binding<Bool>,
        delegate: AdDelegate,
        canShowAds: Bool,
        debugEnabled: Bool = false
    ) -> some View
}
```

### Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `loginCount` | `Binding<Int>` | Persistent login counter. Incremented automatically up to `threshold + 1` |
| `isInitialLogin` | `Binding<Bool>` | Tracks whether the current session is the first login. Reset on view disappear |
| `delegate` | `AdDelegate` | Your ad delegate providing the ad unit ID and lifecycle callbacks |
| `canShowAds` | `Bool` | Master toggle. When `false`, no ads SDK initialization occurs at all |
| `debugEnabled` | `Bool` | Opt-in console logging of ad lifecycle details. Default: `false` (completely silent) |

### Usage Example

```swift
@main
struct MyApp: App {
    @AppStorage("loginCount") private var loginCount = 0
    @State private var isInitialLogin = true

    var body: some Scene {
        WindowGroup {
            ContentView()
                .withAppOpenAds(
                    loginCount: $loginCount,
                    isInitialLogin: $isInitialLogin,
                    delegate: MyAdDelegate(),
                    canShowAds: purchaseManager.showAds
                )
                .loginAdThreshold(3)
        }
    }
}
```

### Ad Display Decision Tree

The internal `showAdIfAuthorized` method evaluates this sequence on every trigger:

1. `canShowAds == false` → **exit** (no SDK initialization, no ad)
2. First eligible call → initializes Google Mobile Ads SDK (once per app lifetime)
3. `loginCount <= loginAdThreshold` → **exit** (threshold not met)
4. ATT status is `.notDetermined` → requests tracking authorization and waits for the answer
   - Answered, whichever answer is given → continues with step 5 in the same call
   - Still `.notDetermined` (the alert wasn't answered) → **exit** (no ad is loaded, and the next trigger asks again)
5. An ad is already on screen → **exit** (nothing is loaded or shown)
6. Reuses a fresh cached ad or starts a load. If a load is already in progress and there is no fresh cached ad, the trigger skips the duplicate load. If the load fails, the next eligible trigger can try again.
7. Presents the ad if a top view controller is available. If there is no presenter, a later eligible trigger can try again.

### Dual Trigger Paths

| Trigger | loginCount incremented? | When |
|---------|------------------------|------|
| Login (view re-appearance) | Yes, if `<= threshold` | After `isInitialLogin` flips to `false` on second+ appearance |
| Foreground return | No | Every `scenePhase` transition to `.active`. Shows no ad while another is on screen; the next trigger after that ad is gone can show one |

### isInitialLogin State Machine

| Event | isInitialLogin before | Action | isInitialLogin after |
|-------|----------------------|--------|---------------------|
| View appears (first time) | `true` | Skip ad logic, flip flag | `false` |
| View appears (subsequent) | `false` | Increment loginCount, show ad | `false` |
| View disappears | any | Reset for next cycle | `true` |

The ad logic **never runs on the very first appearance** after app launch. It starts on the second `.task` execution (after navigation away and back, or re-login).

### Ad Caching & Expiration

Loaded ads are cached as `FullScreenAdInfo` with a 4-hour freshness interval. If a cached ad exists and is not expired, it is reused without a network request. Expiration uses strict comparison: an ad exactly at the freshness boundary is still considered fresh.

### Debug Logging

Pass `debugEnabled: true` to print ad lifecycle details to the console, prefixed with `[NnGoogleAdsKit]`. Nothing is printed when `false` (the default). The flag is threaded internally into both the ad environment (flow decisions) and the ads manager (SDK calls).

Logged events cover every step and exit of the decision tree above:

| Layer | Logged events |
|-------|---------------|
| Flow | `canShowAds` exit, SDK init trigger, threshold exit (with counts), ATT request branch, unanswered-alert exit, ad-already-on-screen exit, cached-ad reuse, load start/success/failure, duplicate-load skip, ad dismissal, failed-to-present (with error) |
| SDK | Mobile Ads SDK start, ATT request + resulting status raw value, resolved ad unit id (shows the test-ID substitution in DEBUG builds), presentation, missing top view controller |

This makes `debugEnabled: true` the primary tool for diagnosing "why isn't my ad showing?" — the console output identifies exactly which decision-tree step exited.

```swift
.withAppOpenAds(
    loginCount: $loginCount,
    isInitialLogin: $isInitialLogin,
    delegate: MyAdDelegate(),
    canShowAds: true,
    debugEnabled: true
)
```

---

## Library: NnGoogleAdsUITestHelpers

A separate product for UI test targets. It links `XCTest`, so add it **only** to a UI test target, never to the app target.

```swift
import NnGoogleAdsUITestHelpers
```

### Enum: TrackingAlertResponse

```swift
public enum TrackingAlertResponse {
    case denyTracking   // taps "Ask App Not to Track"
    case allowTracking  // taps "Allow"
}
```

### Extension: XCUIApplication — handleAdTrackingAlert

Dismisses the App Tracking Transparency alert (via Springboard) and then closes the Google test ad that follows. It taps "Continue to app" or "Skip ad", whichever the ad shows. Both texts belong to the ad, so your app doesn't have to add anything.

```swift
extension XCUIApplication {
    public func handleAdTrackingAlert(
        _ response: TrackingAlertResponse,
        continueButtonID: String = "Continue to app",
        alertTimeout: TimeInterval = 3,
        continueTimeout: TimeInterval = 10
    )
}
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `response` | `TrackingAlertResponse` | Which ATT alert button to tap |
| `continueButtonID` | `String` | Identifier or label of the text that closes the ad. Default: `"Continue to app"`. A value you pass replaces that default, and `"Skip ad"` is always accepted too |
| `alertTimeout` | `TimeInterval` | Seconds to wait for the ATT alert. Default: `3` |
| `continueTimeout` | `TimeInterval` | Seconds to wait for a text that closes the ad. Both texts share this one wait. Default: `10` |

### Behavior

- **Missing alert is tolerated** — if no alert appears within `alertTimeout` (e.g. ATT already determined on that simulator), it goes straight on to closing the ad.
- **Duplicate alert buttons are tolerated** — if iOS lists the alert's button twice, it taps the first match.
- **Either text closes the ad** — it taps the first `staticTexts` element whose identifier or label is `continueButtonID` or `"Skip ad"`. Which one the test ad shows varies, so you don't need a different `continueButtonID` for "Skip ad".
- **Missing ad close text fails the test** — if neither text appears within `continueTimeout`, including when no ad is shown, the test fails with "No way to close the ad was found".

### Usage Example

Use this in a UI test that expects a Google test ad. Configure the app so the tested flow enables ads (`canShowAds == true`) and reaches an ad trigger with `loginCount > loginAdThreshold`. If the trigger happens after launch, drive the app to that point before calling the helper.

```swift
import XCTest
import NnGoogleAdsUITestHelpers

let app = XCUIApplication()
app.launch()
// This test's launch flow triggers an eligible app open ad.
app.handleAdTrackingAlert(.denyTracking)
```

---

## Best Practices

- **Set `canShowAds` to `false` for non-ad users** — When `canShowAds` is `false`, the Google Mobile Ads SDK is never initialized. This avoids unnecessary SDK overhead for users who purchased an ad-free tier.
- **Persist `loginCount` with `@AppStorage`** — The login counter must survive app termination. Use `@AppStorage` or another persistence mechanism to avoid resetting the count.
- **Only `adUnitId` is required on `AdDelegate`** — All five lifecycle callbacks default to no-ops. Only implement the ones you need (e.g., analytics tracking on impression).
- **The same ad attempt continues after the ATT alert** — On the first eligible attempt, either "Allow" or "Ask App Not to Track" lets the attempt proceed to loading and presentation. If the status remains `.notDetermined`, the next eligible trigger requests authorization again.
- **DEBUG builds ignore your `adUnitId`** — The Google test ad unit ID is hardcoded in debug builds. Your real ad unit is only used in release builds.
- **Troubleshoot with `debugEnabled: true`** — Ad display is silent by default; the debug flag prints every decision-tree step and failure path with a `[NnGoogleAdsKit]` prefix. Turn it off (or just omit it) for production.
- **A failed ad load can be retried on the next eligible trigger** — If an ad fails to load (e.g., the device is offline), the next eligible login or foreground return can retry. With `debugEnabled: true`, look for "Failed to load app open ad". `adFailedToPresent(error:)` is reserved for SDK presentation failures.
- **`loginCount` is self-capping** — The counter only increments while `<= threshold`, reaching at most `threshold + 1`. It will not grow unbounded.
- **Attach `.withAppOpenAds` to a persistent root view** — The modifier tracks login state and scene phase. Applying it to transient views (e.g., pushed navigation destinations) resets state incorrectly and causes unpredictable ad behavior.
- **Presentation requires a top view controller** — If the app is backgrounded during the async ad load and there is no foreground active key window, the attempt ends without a delegate callback. A later eligible trigger can try again.
