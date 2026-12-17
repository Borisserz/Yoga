import Foundation
import XCTest
@testable import Yoga1

private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    typealias Handler = @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)

    private static let lock = NSLock()
    nonisolated(unsafe) private static var handlers: [String: Handler] = [:]
    nonisolated(unsafe) private static var requestCounts: [String: Int] = [:]

    static func register(id: String, handler: @escaping Handler) {
        lock.withLock {
            handlers[id] = handler
            requestCounts[id] = 0
        }
    }

    static func unregister(id: String) {
        lock.withLock {
            handlers.removeValue(forKey: id)
            requestCounts.removeValue(forKey: id)
        }
    }

    static func count(for id: String) -> Int {
        lock.withLock { requestCounts[id] ?? 0 }
    }

    override static func canInit(with request: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let testID = request.value(forHTTPHeaderField: "X-Mock-Test-ID")
            ?? request.url?.pathComponents.last
            ?? ""

        let handler: Handler? = Self.lock.withLock {
            if Self.handlers[testID] != nil {
                Self.requestCounts[testID, default: 0] += 1
            }
            return Self.handlers[testID]
        }

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class AIProxyServiceTests: XCTestCase {
    private var suiteName = ""
    private var testDefaults: UserDefaults?

    override func setUp() {
        super.setUp()
        suiteName = "AIProxyServiceTests.\(UUID().uuidString)"
        testDefaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }
        testDefaults = nil
        super.tearDown()
    }

    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: config)
    }

    private static func makeHTTPResponse(url: URL, statusCode: Int) throws -> HTTPURLResponse {
        try XCTUnwrap(
            HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: ["Content-Type": "application/json"])
        )
    }

    private static func bodyData(from request: URLRequest) -> Data? {
        if let direct = request.httpBody {
            return direct
        }
        guard let stream = request.httpBodyStream else {
            return nil
        }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read > 0 {
                data.append(buffer, count: read)
            } else {
                break
            }
        }
        return data
    }

    func testValidatedEndpointEnforcesHTTPSAndAllowedCloudFunctionsHost() {
        let fallback = AIProxyService.defaultEndpointURLString

        XCTAssertEqual(AIProxyService.validatedEndpoint(from: "").absoluteString, fallback)
        XCTAssertEqual(AIProxyService.validatedEndpoint(from: "   ").absoluteString, fallback)
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "http://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxy").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://evil.com/yogaAiProxy").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net:8443/yogaAiProxy").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://user:pass@us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxy").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/").absoluteString,
            fallback
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxyV2").absoluteString,
            "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxyV2"
        )
        XCTAssertEqual(
            AIProxyService.validatedEndpoint(from: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/otherAppFunction").absoluteString,
            fallback
        )
    }

    @MainActor
    func testConsentPersistenceAndOfflineShortCircuitSkipsNetwork() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        MockURLProtocol.register(id: testID) { _ in
            XCTFail("Network should never be called without cloud AI consent")
            throw URLError(.cancelled)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        let service = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            tokenProvider: { "fake-token" }
        )
        XCTAssertFalse(service.hasCloudAIConsent)

        let request = FlowBuilderRequest(goal: .mobility, focusZones: [.neck], level: 1, durationMinutes: 15, includeBreathing: true)
        let plan = await service.buildFlow(request: request, preferCloud: true)
        XCTAssertFalse(plan.isAIGenerated)
        XCTAssertEqual(MockURLProtocol.count(for: testID), 0)

        service.hasCloudAIConsent = true
        let reloaded = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            tokenProvider: { "fake-token" }
        )
        XCTAssertTrue(reloaded.hasCloudAIConsent)
    }

    @MainActor
    func testBuildFlowCloudSuccessSanitizesAndAttachesBearerToken() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        MockURLProtocol.register(id: testID) { req in
            XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer test-firebase-jwt")
            let rawBody = Self.bodyData(from: req)
            let json = try JSONSerialization.jsonObject(with: XCTUnwrap(rawBody)) as? [String: Any]
            XCTAssertEqual(json?["mode"] as? String, "build_flow")
            XCTAssertNil(json?["uid"])
            XCTAssertNil(json?["email"])

            let payload: [String: Any] = [
                "title": "Cloud Spine Unwind",
                "rationale": "Smoothly opens upper back.",
                "poseKeys": ["cat_cow", "not_a_real_pose", "downward_dog", "balasana"],
                "breathKey": "breath.coherent"
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return (try Self.makeHTTPResponse(url: endpoint, statusCode: 200), data)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        let service = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            tokenProvider: { "test-firebase-jwt" }
        )
        service.hasCloudAIConsent = true

        let request = FlowBuilderRequest(goal: .mobility, focusZones: [.back], level: 2, durationMinutes: 15, includeBreathing: true)
        let plan = await service.buildFlow(request: request, preferCloud: true)

        XCTAssertTrue(plan.isAIGenerated)
        XCTAssertEqual(plan.title, "Cloud Spine Unwind")
        XCTAssertEqual(plan.poseKeys, ["cat_cow", "downward_dog", "balasana"])
        XCTAssertEqual(plan.breathPatternKey, "breath.coherent")
    }

    @MainActor
    func testBuildFlowFallsBackLocallyOnHallucinatedPoses429AndMalformedJSON() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let request = FlowBuilderRequest(goal: .balance, focusZones: [.core], level: 2, durationMinutes: 15, includeBreathing: true)
        let expectedLocal = FlowBuilderEngine.build(request: request)

        // 1. Hallucinated poses (< 3 valid poses)
        let hallucinatedID = UUID().uuidString
        let hallucinatedURL = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(hallucinatedID)"))
        MockURLProtocol.register(id: hallucinatedID) { _ in
            let data = try JSONSerialization.data(withJSONObject: [
                "title": "Bad AI Flow",
                "rationale": "Only one real pose.",
                "poseKeys": ["cat_cow", "dragon_flight_99"],
                "breathKey": NSNull()
            ])
            return (try Self.makeHTTPResponse(url: hallucinatedURL, statusCode: 200), data)
        }
        defer { MockURLProtocol.unregister(id: hallucinatedID) }

        let hallucinatedService = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { hallucinatedURL },
            tokenProvider: { "jwt" }
        )
        hallucinatedService.hasCloudAIConsent = true
        let fallbackFromHallucination = await hallucinatedService.buildFlow(request: request, preferCloud: true)
        XCTAssertFalse(fallbackFromHallucination.isAIGenerated)
        XCTAssertEqual(fallbackFromHallucination.poseKeys, expectedLocal.poseKeys)

        // 2. HTTP 429 rate limit
        let rateLimitID = UUID().uuidString
        let rateLimitURL = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(rateLimitID)"))
        MockURLProtocol.register(id: rateLimitID) { _ in
            let data = Data("{\"error\":\"rate_limit_exceeded\"}".utf8)
            return (try Self.makeHTTPResponse(url: rateLimitURL, statusCode: 429), data)
        }
        defer { MockURLProtocol.unregister(id: rateLimitID) }

        let rateLimitedService = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { rateLimitURL },
            tokenProvider: { "jwt" }
        )
        rateLimitedService.hasCloudAIConsent = true
        let fallbackFrom429 = await rateLimitedService.buildFlow(request: request, preferCloud: true)
        XCTAssertFalse(fallbackFrom429.isAIGenerated)
        XCTAssertEqual(fallbackFrom429.poseKeys, expectedLocal.poseKeys)

        // 3. Malformed JSON
        let badJsonID = UUID().uuidString
        let badJsonURL = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(badJsonID)"))
        MockURLProtocol.register(id: badJsonID) { _ in
            (try Self.makeHTTPResponse(url: badJsonURL, statusCode: 200), Data("{broken".utf8))
        }
        defer { MockURLProtocol.unregister(id: badJsonID) }

        let badJsonService = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { badJsonURL },
            tokenProvider: { "jwt" }
        )
        badJsonService.hasCloudAIConsent = true
        let fallbackFromBadJSON = await badJsonService.buildFlow(request: request, preferCloud: true)
        XCTAssertFalse(fallbackFromBadJSON.isAIGenerated)
        XCTAssertEqual(fallbackFromBadJSON.poseKeys, expectedLocal.poseKeys)
    }

    @MainActor
    func testReflectOnJournalCloudSuccessAndOfflineFallback() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        // Offline when consent is false
        let offlineService = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            tokenProvider: { "jwt" }
        )
        let offlineRu = await offlineService.reflectOnJournal(
            entries: [(moodKey: "stressed", text: "Busy afternoon")],
            localeCode: "ru"
        )
        XCTAssertFalse(offlineRu.isAIGenerated)
        XCTAssertFalse(offlineRu.reflection.isEmpty)
        XCTAssertNotNil(offlineRu.suggestedFocus)

        // Cloud success when consent is true
        MockURLProtocol.register(id: testID) { _ in
            let data = try JSONSerialization.data(withJSONObject: [
                "reflection": "Your steadiness shines through today.",
                "suggestedFocus": "Slow diaphragmatic breath"
            ])
            return (try Self.makeHTTPResponse(url: endpoint, statusCode: 200), data)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        offlineService.hasCloudAIConsent = true
        let cloudResult = await offlineService.reflectOnJournal(
            entries: [(moodKey: "calm", text: "Balanced morning practice")],
            localeCode: "en"
        )
        XCTAssertTrue(cloudResult.isAIGenerated)
        XCTAssertEqual(cloudResult.reflection, "Your steadiness shines through today.")
        XCTAssertEqual(cloudResult.suggestedFocus, "Slow diaphragmatic breath")
    }
}

extension AIProxyServiceTests {
    @MainActor
    func testPreferCloudFalseAndNilTokenSkipNetwork() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        MockURLProtocol.register(id: testID) { _ in
            XCTFail("Network should not be called when preferCloud is false or token is nil")
            throw URLError(.cancelled)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        let request = FlowBuilderRequest(goal: .mobility, focusZones: [.back], level: 1, durationMinutes: 10, includeBreathing: false)
        let serviceWithToken = AIProxyService(defaults: defaults, session: makeSession(), endpointProvider: { endpoint }, tokenProvider: { "jwt" })
        serviceWithToken.hasCloudAIConsent = true
        let localOverridePlan = await serviceWithToken.buildFlow(request: request, preferCloud: false)
        XCTAssertFalse(localOverridePlan.isAIGenerated)

        let serviceWithoutToken = AIProxyService(defaults: defaults, session: makeSession(), endpointProvider: { endpoint }, tokenProvider: { nil })
        serviceWithoutToken.hasCloudAIConsent = true
        let nilTokenPlan = await serviceWithoutToken.buildFlow(request: request, preferCloud: true)
        XCTAssertFalse(nilTokenPlan.isAIGenerated)
        let nilReflection = await serviceWithoutToken.reflectOnJournal(entries: [(moodKey: "calm", text: "Quiet breath")], localeCode: "en")
        XCTAssertFalse(nilReflection.isAIGenerated)
        XCTAssertEqual(MockURLProtocol.count(for: testID), 0)
    }

    @MainActor
    func testReflectOnJournalFallsBackOfflineOn429And502() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        for statusCode in [429, 502] {
            let testID = UUID().uuidString
            let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))
            MockURLProtocol.register(id: testID) { _ in
                (try Self.makeHTTPResponse(url: endpoint, statusCode: statusCode), Data("{\"error\":\"unavailable\"}".utf8))
            }
            defer { MockURLProtocol.unregister(id: testID) }

            let service = AIProxyService(defaults: defaults, session: makeSession(), endpointProvider: { endpoint }, tokenProvider: { "jwt" })
            service.hasCloudAIConsent = true
            let result = await service.reflectOnJournal(entries: [(moodKey: "mood.tired", text: "Long day at the desk")], localeCode: "en")
            XCTAssertFalse(result.isAIGenerated)
            XCTAssertFalse(result.reflection.isEmpty)
            XCTAssertEqual(result.suggestedFocus, "Slow restorative breathing")
            if statusCode == 429 {
                XCTAssertEqual(service.lastFallbackReason, "ai.quota_limit_notice")
            }
        }
    }

    @MainActor
    func testAttachesAppCheckHeaderAndRetriesOn401WithForcedRefresh() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        MockURLProtocol.register(id: testID) { req in
            XCTAssertEqual(req.value(forHTTPHeaderField: "X-Firebase-AppCheck"), "app-check-jwt")
            let auth = req.value(forHTTPHeaderField: "Authorization")
            if auth == "Bearer stale-jwt" {
                return (try Self.makeHTTPResponse(url: endpoint, statusCode: 401), Data("{\"error\":\"unauthorized\"}".utf8))
            }
            XCTAssertEqual(auth, "Bearer fresh-jwt")
            let data = try JSONSerialization.data(withJSONObject: [
                "reflection": "Fresh token succeeded.",
                "suggestedFocus": "Steady breath"
            ])
            return (try Self.makeHTTPResponse(url: endpoint, statusCode: 200), data)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        let service = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            refreshingTokenProvider: { forceRefresh in
                forceRefresh ? "fresh-jwt" : "stale-jwt"
            },
            appCheckTokenProvider: { "app-check-jwt" },
            cloudEnabledProvider: { true }
        )
        service.hasCloudAIConsent = true
        let result = await service.reflectOnJournal(entries: [(moodKey: "mood.calm", text: "Steady")], localeCode: "en")
        XCTAssertTrue(result.isAIGenerated)
        XCTAssertEqual(result.reflection, "Fresh token succeeded.")
        XCTAssertEqual(MockURLProtocol.count(for: testID), 2)
    }

    @MainActor
    func testRefreshesAppCheckTokenOn401AndRespectsKillSwitch() async throws {
        let defaults = try XCTUnwrap(testDefaults)
        let testID = UUID().uuidString
        let endpoint = try XCTUnwrap(URL(string: "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/\(testID)"))

        MockURLProtocol.register(id: testID) { req in
            XCTAssertFalse((req.value(forHTTPHeaderField: "X-Device-Install-ID") ?? "").isEmpty)
            if req.value(forHTTPHeaderField: "X-Firebase-AppCheck") == "stale-appcheck" {
                return (try Self.makeHTTPResponse(url: endpoint, statusCode: 401), Data("{\"error\":\"unauthorized_app_check\"}".utf8))
            }
            XCTAssertEqual(req.value(forHTTPHeaderField: "X-Firebase-AppCheck"), "fresh-appcheck")
            let data = try JSONSerialization.data(withJSONObject: [
                "reflection": "Fresh App Check succeeded.",
                "suggestedFocus": "Steady breath"
            ])
            return (try Self.makeHTTPResponse(url: endpoint, statusCode: 200), data)
        }
        defer { MockURLProtocol.unregister(id: testID) }

        let service = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            refreshingTokenProvider: { _ in "valid-jwt" },
            refreshingAppCheckTokenProvider: { force in force ? "fresh-appcheck" : "stale-appcheck" },
            cloudEnabledProvider: { true }
        )
        service.hasCloudAIConsent = true
        let result = await service.reflectOnJournal(entries: [(moodKey: "mood.calm", text: "Steady")], localeCode: "en")
        XCTAssertTrue(result.isAIGenerated)
        XCTAssertEqual(MockURLProtocol.count(for: testID), 2)

        let killSwitched = AIProxyService(
            defaults: defaults,
            session: makeSession(),
            endpointProvider: { endpoint },
            tokenProvider: { "valid-jwt" },
            cloudEnabledProvider: { false }
        )
        killSwitched.hasCloudAIConsent = true
        let offline = await killSwitched.reflectOnJournal(entries: [(moodKey: "mood.calm", text: "Steady")], localeCode: "en")
        XCTAssertFalse(offline.isAIGenerated)
        XCTAssertEqual(MockURLProtocol.count(for: testID), 2)
    }
}
