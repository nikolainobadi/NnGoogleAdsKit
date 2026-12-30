import Testing
import GoogleMobileAds
import NnSwiftTestingHelpers
@testable import NnGoogleAdsKit

@MainActor
@LeakTracked
final class AppOpenAdsENVTests {
    @Test
    func `Starting values empty`() {
        let (sut, delegate, manager) = makeSUT()
        
        #expect(!sut.isLoadingAd)
        #expect(sut.nextAd == nil)
        #expect(!sut.didInitializeAds)
        #expect(!manager.didInitializeAds)
        #expect(manager.unitIdToLoad == nil)
        #expect(!manager.didRequestTrackingAuth)
        #expect(delegate.recordedEvent == nil)
    }
    
    @Test
    func `Does nothing if ads cannot be shown`() async {
        let (sut, delegate, manager) = makeSUT()
        
        await sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: false)
        
        #expect(!manager.didInitializeAds)
        #expect(manager.unitIdToLoad == nil)
        #expect(delegate.recordedEvent == nil)
    }
    
    @Test
    func `Initializes Mobile Ads if not initialized`() async {
        let (sut, _, manager) = makeSUT()
        
        await sut.showAdIfAuthorized(loginCount: 2, threshold: 3, canShowAds: true)
        
        #expect(manager.didInitializeAds)
    }
    
    @Test
    func `Requests tracking authorization if auth status not set`() async {
        let (sut, _, manager) = makeSUT(didSetAuthStatus: false)
        
        await sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        
        #expect(manager.didRequestTrackingAuth)
    }
    
    @Test
    func `Loads and presents ad if authorized and login count exceeds threshold`() async throws {
        let (sut, delegate, manager) = makeSUT(didSetAuthStatus: true, loadsAd: true)

        await sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let unitIdToLoad = try #require(manager.unitIdToLoad)
        #expect(unitIdToLoad == delegate.adUnitId)
    }
}

// MARK: - Tracking Alert
extension AppOpenAdsENVTests {
    @Test
    func `Loads no ad while the tracking alert is unanswered`() async {
        let result = makeSUT(didSetAuthStatus: false, loadsAd: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        #expect(result.manager.unitIdToLoad == nil)
    }

    @Test
    func `Loads an ad as soon as the tracking alert is answered`() async throws {
        let result = makeSUT(didSetAuthStatus: false, loadsAd: true, answersTrackingAlert: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let unitIdToLoad = try #require(result.manager.unitIdToLoad)
        #expect(unitIdToLoad == result.delegate.adUnitId)
    }

    @Test
    func `Shows an ad as soon as the tracking alert is answered`() async throws {
        let result = makeSUT(didSetAuthStatus: false, loadsAd: true, answersTrackingAlert: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let shownAd = try #require(result.manager.adsToPresent.first)
        #expect(result.manager.adsToPresent == [shownAd])
    }
}

// MARK: - Consecutive Ads
extension AppOpenAdsENVTests {
    @Test
    func `Shows another ad after the last one is dismissed`() async throws {
        let result = makeSUT(didSetAuthStatus: true, loadsAd: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        let shownAd = try #require(result.manager.adsToPresent.first)
        result.sut.adDidDismissFullScreenContent(shownAd)
        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        #expect(result.manager.adsToPresent == [shownAd, shownAd])
    }

    @Test
    func `Shows another ad after the last one fails to present`() async throws {
        let result = makeSUT(didSetAuthStatus: true, loadsAd: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        let shownAd = try #require(result.manager.adsToPresent.first)
        result.sut.ad(shownAd, didFailToPresentFullScreenContentWithError: NSError(domain: "Test", code: 0))
        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        #expect(result.manager.adsToPresent == [shownAd, shownAd])
    }

    @Test
    func `Tries another ad when the last one had nowhere to appear`() async throws {
        let result = makeSUT(didSetAuthStatus: true, loadsAd: true, canPresentAds: false)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let firstAd = try #require(result.manager.adsToPresent.first)
        #expect(result.manager.adsToPresent == [firstAd, firstAd])
    }

    @Test
    func `Shows only one ad when the app becomes active while an ad is on screen`() async throws {
        let result = makeSUT(didSetAuthStatus: true, loadsAd: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let shownAd = try #require(result.manager.adsToPresent.first)
        #expect(result.manager.adsToPresent == [shownAd])
    }
}

// MARK: - Failed Loads
extension AppOpenAdsENVTests {
    @Test
    func `Shows an ad on the next attempt after one fails to load`() async throws {
        let result = makeSUT(didSetAuthStatus: true, loadsAd: true, failsFirstLoad: true)

        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)
        await result.sut.showAdIfAuthorized(loginCount: 5, threshold: 3, canShowAds: true)

        let first = try #require(result.manager.adsToPresent.first)
        #expect(result.manager.adsToPresent == [first])
    }
}

// MARK: - SUT
private extension AppOpenAdsENVTests {
    func makeSUT(adUnitId: String = "myAddUnitId", didSetAuthStatus: Bool = false, loadsAd: Bool = false, answersTrackingAlert: Bool = false, canPresentAds: Bool = true, failsFirstLoad: Bool = false, fileID: String = #fileID, filePath: String = #filePath, line: Int = #line, column: Int = #column) -> (sut: AppOpenAdsENV, delegate: MockDelegate, manager: MockManager) {
        let delegate = MockDelegate(adUnitId: adUnitId)
        let manager = MockManager(adToLoad: loadsAd ? MockAppOpenAd() : nil, didSetAuthStatus: didSetAuthStatus, answersTrackingAlert: answersTrackingAlert, canPresentAds: canPresentAds, failsFirstLoad: failsFirstLoad)
        let sut = AppOpenAdsENV(delegate: delegate, adManager: manager)
        
        trackForMemoryLeaks(sut, fileID: fileID, filePath: filePath, line: line, column: column)
        trackForMemoryLeaks(manager, fileID: fileID, filePath: filePath, line: line, column: column)
        trackForMemoryLeaks(delegate, fileID: fileID, filePath: filePath, line: line, column: column)
        
        return (sut, delegate, manager)
    }
}

// MARK: - Mocks
private extension AppOpenAdsENVTests {
    final class MockManager: AdService, @unchecked Sendable {
        private let adToLoad: AppOpenAd?
        private let answersTrackingAlert: Bool
        private let canPresentAds: Bool
        private let failsFirstLoad: Bool
        private(set) var didSetAuthStatus: Bool
        private(set) var adsToPresent: [AppOpenAd] = []
        private(set) var unitIdToLoad: String?
        private(set) var didInitializeAds = false
        private(set) var didRequestTrackingAuth = false
        
        init(adToLoad: AppOpenAd?, didSetAuthStatus: Bool, answersTrackingAlert: Bool, canPresentAds: Bool, failsFirstLoad: Bool) {
            self.adToLoad = adToLoad
            self.didSetAuthStatus = didSetAuthStatus
            self.answersTrackingAlert = answersTrackingAlert
            self.canPresentAds = canPresentAds
            self.failsFirstLoad = failsFirstLoad
        }
        
        func initializeMobileAds() {
            didInitializeAds = true
        }
        
        func requestTrackingAuthorization() async {
            didRequestTrackingAuth = true

            if answersTrackingAlert {
                didSetAuthStatus = true
            }
        }
        
        func loadAppOpenAd(unitId: String) async -> AppOpenAd? {
            let isFirstLoad = unitIdToLoad == nil
            unitIdToLoad = unitId

            return failsFirstLoad && isFirstLoad ? nil : adToLoad
        }

        @MainActor
        func presentAd(_ ad: AppOpenAd) -> Bool {
            adsToPresent.append(ad)
            return canPresentAds
        }
    }
    
    final class MockDelegate: AdDelegate {
        let adUnitId: String
        private(set) var recordedEvent: String?

        init(adUnitId: String) {
            self.adUnitId = adUnitId
        }

        func adDidDismiss() {
            recordedEvent = "adDidDismiss"
        }

        func adWillDismiss() {
            recordedEvent = "adWillDismiss"
        }

        func adDidRecordClick() {
            recordedEvent = "adDidRecordClick"
        }

        func adDidRecordImpression() {
            recordedEvent = "adDidRecordImpression"
        }

        func adFailedToPresent(error: Error) {
            recordedEvent = "adFailedToPresent"
        }
    }
    
    final class MockAppOpenAd: AppOpenAd, @unchecked Sendable { }
}
