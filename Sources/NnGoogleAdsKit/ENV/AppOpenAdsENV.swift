import Foundation
import GoogleMobileAds

/// Manages the environment for handling app open ads, including initialization, loading, and display conditions.
@MainActor
final class AppOpenAdsENV: NSObject, ObservableObject {
    private let delegate: AdDelegate
    private let adManager: AdService
    private let debugEnabled: Bool

    private(set) var isLoadingAd = false
    private(set) var isShowingAd = false
    private(set) var didInitializeAds = false
    private(set) var nextAd: FullScreenAdInfo<AppOpenAd>?

    /// Initializes the app open ads environment.
    /// - Parameters:
    ///   - delegate: An optional delegate for handling ad events.
    ///   - adManager: The service responsible for SDK initialization, tracking authorization, and ad loading.
    ///   - debugEnabled: When `true`, prints ad lifecycle details to the console. Nothing is printed when `false` (default).
    ///
    /// The delegate provides necessary configuration such as the ad unit ID and ad visibility authorization.
    init(delegate: AdDelegate, adManager: AdService, debugEnabled: Bool = false) {
        self.delegate = delegate
        self.adManager = adManager
        self.debugEnabled = debugEnabled
    }
}


// MARK: - Actions
extension AppOpenAdsENV {
    /// Shows an ad if the user is authorized and the login count meets the specified threshold.
    ///
    /// This function ensures the ads are initialized and only shown if the `loginCount` is greater than the threshold,
    /// and if the delegate allows ads to be displayed.
    ///
    /// If the tracking alert hasn't been answered yet, it's requested first, and the ad follows as soon as it's answered.
    ///
    /// - Parameters:
    ///   - loginCount: The current login count.
    ///   - threshold: The number of logins required before starting ads.
    func showAdIfAuthorized(loginCount: Int, threshold: Int, canShowAds: Bool) async {
        guard canShowAds else {
            log("Ads are disabled for this session (canShowAds is false), skipping ad flow")
            return
        }

        if !didInitializeAds {
            log("Initializing Mobile Ads SDK")
            adManager.initializeMobileAds()
            didInitializeAds = true
        }

        guard loginCount > threshold else {
            log("Login count (\(loginCount)) has not exceeded threshold (\(threshold)), skipping ad display")
            return
        }

        if !adManager.didSetAuthStatus {
            log("Tracking authorization status not determined, requesting authorization")
            await adManager.requestTrackingAuthorization()

            guard adManager.didSetAuthStatus else {
                log("Tracking alert was not answered, skipping ad display")
                return
            }
        }

        guard !isShowingAd else {
            log("An ad is already on screen, skipping ad display")
            return
        }

        if let adToDisplay = await getAdToDisplay() {
            presentAd(adToDisplay.ad)
        }
    }
}


// MARK: - Delegate
extension AppOpenAdsENV: FullScreenContentDelegate {
    func adDidRecordClick(_ ad: FullScreenPresentingAd) {
        delegate.adDidRecordClick()
    }
    
    func adDidRecordImpression(_ ad: FullScreenPresentingAd) {
        delegate.adDidRecordImpression()
    }
    
    func adWillDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        delegate.adWillDismiss()
    }
    
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        log("Ad dismissed, clearing cached ad")
        isShowingAd = false
        nextAd = nil
        delegate.adDidDismiss()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        log("Ad failed to present: \(error.localizedDescription)")
        isShowingAd = false
        nextAd = nil
        delegate.adFailedToPresent(error: error)
        Task { [weak self] in
            self?.nextAd = await self?.loadNextAd()
        }
    }
}


// MARK: - Private Methods
private extension AppOpenAdsENV {
    /// Presents the given ad and remembers that it's on screen.
    /// - Parameter ad: The app open ad to present.
    func presentAd(_ ad: AppOpenAd) {
        // Set before presenting, because the SDK can report a failure during the call, which clears it.
        isShowingAd = true

        if !adManager.presentAd(ad) {
            isShowingAd = false
        }
    }

    /// Retrieves an ad to display if available and not expired, otherwise loads a new ad.
    /// - Returns: A valid, non-expired ad if available, otherwise loads a new ad asynchronously.
    func getAdToDisplay() async -> FullScreenAdInfo<AppOpenAd>? {
        if let nextAd, !nextAd.isExpired {
            log("Reusing cached ad that is still fresh")
            return nextAd
        }

        return await loadNextAd()
    }

    /// Loads the next ad asynchronously.
    /// - Returns: The next ad if successfully loaded, otherwise `nil`.
    func loadNextAd() async -> FullScreenAdInfo<AppOpenAd>? {
        if isLoadingAd {
            log("Ad load already in progress, skipping duplicate load")
            return nil
        }

        isLoadingAd = true
        defer { isLoadingAd = false }

        log("Loading next app open ad")

        guard let ad = await adManager.loadAppOpenAd(unitId: delegate.adUnitId) else {
            log("Failed to load app open ad")
            return nil
        }

        log("App open ad loaded successfully")
        ad.fullScreenContentDelegate = self

        return .init(ad: ad)
    }

    /// Prints a message to the console when debug logging is enabled.
    ///
    /// - Parameter message: The message to print.
    func log(_ message: String) {
        AdsKitLogger.log(message, isEnabled: debugEnabled)
    }
}


// MARK: - Dependencies
protocol AdService: Sendable {
    var didSetAuthStatus: Bool { get }
    
    func initializeMobileAds()
    func requestTrackingAuthorization() async
    func loadAppOpenAd(unitId: String) async -> AppOpenAd?

    /// Presents the given ad.
    /// - Returns: Whether there was a view controller to present the ad from.
    @MainActor func presentAd(_ ad: AppOpenAd) -> Bool
}

/// A protocol that defines the requirements for handling ad-related events in an app.
///
/// Conforming to this protocol allows an object to respond to various ad lifecycle events,
/// such as dismissals, clicks, impressions, and presentation errors. It also provides the
/// configuration needed to manage ad display permissions.
public protocol AdDelegate {
    /// The ad unit ID used to load and display ads.
    var adUnitId: String { get }
    
    /// Called when an ad has completely dismissed.
    ///
    /// This method is called after the ad has been fully removed from the screen, making it
    /// suitable for resetting state or triggering any post-dismissal actions.
    func adDidDismiss()
    
    /// Called when an ad is about to be dismissed.
    ///
    /// This method is called just before the ad starts to disappear, making it ideal for
    /// performing actions or notifying other components that the ad is closing.
    func adWillDismiss()
    
    /// Called when the user records a click on the ad.
    ///
    /// This method is triggered each time the user interacts with the ad by clicking on it,
    /// allowing tracking of ad engagement.
    func adDidRecordClick()
    
    /// Called when the ad records an impression.
    ///
    /// This method is triggered when the ad is displayed and registers an impression, enabling
    /// tracking of the ad's viewability.
    func adDidRecordImpression()
    
    /// Called when the ad fails to present due to an error.
    ///
    /// This method is called if there is an error when trying to show the ad, providing an
    /// opportunity to log or handle the error.
    /// - Parameter error: The error that prevented the ad from presenting.
    func adFailedToPresent(error: Error)
}

public extension AdDelegate {
    /// Default implementation that does nothing when an ad is dismissed.
    func adDidDismiss() { }
    
    /// Default implementation that does nothing when an ad is about to be dismissed.
    func adWillDismiss() { }
    
    /// Default implementation that does nothing when a click is recorded on the ad.
    func adDidRecordClick() { }
    
    /// Default implementation that does nothing when an impression is recorded for the ad.
    func adDidRecordImpression() { }
    
    /// Default implementation that does nothing when the ad fails to present.
    /// - Parameter error: The error that prevented the ad from presenting.
    func adFailedToPresent(error: Error) { }
}
