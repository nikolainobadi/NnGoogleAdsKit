import XCTest

/// The user's response to the App Tracking Transparency alert during a UI test.
public enum TrackingAlertResponse {
    /// Tap "Ask App Not to Track" to deny tracking permission.
    case denyTracking
    /// Tap "Allow" to grant tracking permission.
    case allowTracking
}

extension XCUIApplication {
    /// Dismisses the iOS App Tracking Transparency alert, then closes the ad that follows.
    ///
    /// The ad is closed by tapping the first text that matches `continueButtonID` or `"Skip ad"`, whichever appears.
    /// The test fails if neither appears within `continueTimeout`.
    ///
    /// Call this early in your UI test launch sequence when your app shows ads that trigger the tracking permission dialog.
    ///
    /// ```swift
    /// let app = XCUIApplication()
    /// app.launch()
    /// app.handleAdTrackingAlert(.denyTracking)
    /// ```
    ///
    /// - Parameters:
    ///   - response: The tracking alert action to take — either ``TrackingAlertResponse/denyTracking`` or ``TrackingAlertResponse/allowTracking``.
    ///   - continueButtonID: The accessibility identifier or label of the text that closes the ad. Defaults to `"Continue to app"`. `"Skip ad"` is always accepted too.
    ///   - alertTimeout: Maximum time in seconds to wait for the tracking alert to appear. Defaults to `3`.
    ///   - continueTimeout: Maximum time in seconds to wait for a text that closes the ad to appear. Defaults to `10`.
    public func handleAdTrackingAlert(
        _ response: TrackingAlertResponse,
        continueButtonID: String = "Continue to app",
        alertTimeout: TimeInterval = 3,
        continueTimeout: TimeInterval = 10
    ) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        if alert.waitForExistence(timeout: alertTimeout) {
            let buttonLabel: String = switch response {
            case .denyTracking: "Ask App Not to Track"
            case .allowTracking: "Allow"
            }
            alert.buttons[buttonLabel].firstMatch.tap()
        }

        let closingTexts = [continueButtonID, "Skip ad"]
        let closesAd = NSPredicate(format: "identifier IN %@ OR label IN %@", closingTexts, closingTexts)
        let closeAdText = staticTexts.matching(closesAd).firstMatch
        XCTAssertTrue(closeAdText.waitForExistence(timeout: continueTimeout), "No way to close the ad was found")
        closeAdText.tap()
    }
}
