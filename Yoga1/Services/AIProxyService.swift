import Foundation
import Observation

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif
#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
#endif

/// Privacy-first client for the Firebase `yogaAiProxy` Cloud Function.
///
/// Requires explicit user opt-in (`hasCloudAIConsent`), sends only anonymized
/// practice preferences or short mood excerpts, and falls back to
/// deterministic local engines on any network, auth, quota, or validation issue.
@MainActor
@Observable
final class AIProxyService {
    static let shared = AIProxyService()

    nonisolated static let consentDefaultsKey = "yoga_ai_cloud_consent_v1"
    nonisolated static let allowedHost = "us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net"
    nonisolated static let defaultEndpointURLString = "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxy"
    private static let requestTimeoutSeconds: TimeInterval = 28

    struct JournalReflectionResult: Equatable, Sendable {
        let reflection: String
        let suggestedFocus: String?
        let isAIGenerated: Bool
    }

    private let defaults: UserDefaults
    private let session: URLSession
    private let endpointProvider: @Sendable () async -> URL
    private let tokenProvider: @Sendable (_ forceRefresh: Bool) async -> String?
    private let appCheckTokenProvider: @Sendable (_ forceRefresh: Bool) async -> String?
    private let authBootstrap: @Sendable () async -> Void
    private let cloudEnabledProvider: @Sendable () async -> Bool
    private let deviceInstallIdProvider: @Sendable () -> String

    var lastFallbackReason: String?

    var hasCloudAIConsent: Bool {
        didSet {
            defaults.set(hasCloudAIConsent, forKey: Self.consentDefaultsKey)
        }
    }

    init(
        defaults: UserDefaults = .standard,
        session: URLSession = .shared,
        endpointProvider: (@Sendable () async -> URL)? = nil,
        tokenProvider: (@Sendable () async -> String?)? = nil,
        refreshingTokenProvider: (@Sendable (_ forceRefresh: Bool) async -> String?)? = nil,
        appCheckTokenProvider: (@Sendable () async -> String?)? = nil,
        refreshingAppCheckTokenProvider: (@Sendable (_ forceRefresh: Bool) async -> String?)? = nil,
        authBootstrap: (@Sendable () async -> Void)? = nil,
        cloudEnabledProvider: (@Sendable () async -> Bool)? = nil,
        deviceInstallIdProvider: (@Sendable () -> String)? = nil
    ) {
        self.defaults = defaults
        self.session = session
        self.hasCloudAIConsent = defaults.bool(forKey: Self.consentDefaultsKey)
        self.endpointProvider = endpointProvider ?? {
            let override = await RemoteConfigManager.shared.aiProxyURLString
            return Self.validatedEndpoint(from: override)
        }
        if let refreshingTokenProvider {
            self.tokenProvider = refreshingTokenProvider
        } else if let tokenProvider {
            self.tokenProvider = { _ in await tokenProvider() }
        } else {
            self.tokenProvider = { forceRefresh in
                await Self.fetchFirebaseIDToken(forceRefresh: forceRefresh)
            }
        }
        if let refreshingAppCheckTokenProvider {
            self.appCheckTokenProvider = refreshingAppCheckTokenProvider
        } else if let appCheckTokenProvider {
            self.appCheckTokenProvider = { _ in await appCheckTokenProvider() }
        } else {
            self.appCheckTokenProvider = { forceRefresh in
                await Self.fetchAppCheckToken(forceRefresh: forceRefresh)
            }
        }
        self.authBootstrap = authBootstrap ?? {
            if tokenProvider == nil && refreshingTokenProvider == nil {
                await Self.ensureAnonymousSignIn()
            }
        }
        self.cloudEnabledProvider = cloudEnabledProvider ?? {
            await RemoteConfigManager.shared.isCloudAIEnabled
        }
        self.deviceInstallIdProvider = deviceInstallIdProvider ?? {
            DeviceInstallIdentifier.current
        }
    }

    nonisolated deinit {}

    func clearFallbackReason() {
        lastFallbackReason = nil
    }

    nonisolated static func validatedEndpoint(from overrideURLString: String) -> URL {
        let trimmed = overrideURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty,
           let components = URLComponents(string: trimmed),
           components.scheme?.lowercased() == "https",
           components.host?.lowercased() == allowedHost,
           components.port == nil,
           components.user == nil,
           components.password == nil,
           components.path.hasPrefix("/yogaAiProxy"),
           let validURL = components.url {
            return validURL
        }
        var fallback = URLComponents()
        fallback.scheme = "https"
        fallback.host = allowedHost
        fallback.path = "/yogaAiProxy"
        return fallback.url ?? URL(filePath: "/")
    }

    func buildFlow(request: FlowBuilderRequest, preferCloud: Bool = true) async -> GeneratedFlowPlan {
        lastFallbackReason = nil
        guard preferCloud, hasCloudAIConsent, await cloudEnabledProvider() else {
            return FlowBuilderEngine.build(request: request)
        }
        guard let token = await resolveIDToken() else {
            return FlowBuilderEngine.build(request: request)
        }
        let allowedPoseKeys = Array(YogaLibrary.poses(forLevel: request.clampedLevel).map(\.key).prefix(64))
        guard !allowedPoseKeys.isEmpty else {
            return FlowBuilderEngine.build(request: request)
        }

        let allowedBreathKeys = request.includeBreathing
            ? Array(YogaLibrary.breathPatterns.map(\.titleKey).prefix(16))
            : []

        let payload = BuildFlowRequestPayload(
            goal: request.goal.rawValue,
            focusZones: Array(request.focusZones.map(\.rawValue).sorted().prefix(7)),
            level: request.clampedLevel,
            durationMinutes: request.clampedDurationMinutes,
            includeBreathing: request.includeBreathing,
            locale: AppLocale.languageCode,
            allowedPoseKeys: allowedPoseKeys,
            allowedBreathKeys: allowedBreathKeys
        )

        guard let response: BuildFlowCloudResponse = await performProxyRequest(payload: payload, idToken: token) else {
            return FlowBuilderEngine.build(request: request)
        }

        return FlowBuilderEngine.fromCloudResponse(
            title: response.title,
            rationale: response.rationale,
            poseKeys: response.poseKeys,
            breathKey: response.breathKey,
            request: request
        )
    }

    func reflectOnJournal(
        entries: [(moodKey: String, text: String)],
        localeCode: String = AppLocale.languageCode
    ) async -> JournalReflectionResult {
        lastFallbackReason = nil
        let normalizedLocale = Self.normalizedLocaleCode(localeCode)
        let fallback = offlineReflection(for: entries, localeCode: normalizedLocale)

        guard hasCloudAIConsent, !entries.isEmpty, await cloudEnabledProvider() else {
            return fallback
        }
        guard let token = await resolveIDToken() else {
            return fallback
        }

        let sanitizedEntries: [JournalEntryPayload] = entries.prefix(7).map { entry in
            let mood = entry.moodKey.trimmingCharacters(in: .whitespacesAndNewlines)
            let excerpt = String(entry.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280))
            return JournalEntryPayload(
                moodKey: mood.isEmpty ? "calm" : String(mood.prefix(40)),
                excerpt: excerpt
            )
        }

        let payload = JournalReflectionPayload(locale: normalizedLocale, entries: sanitizedEntries)
        guard let response: JournalReflectionCloudResponse = await performProxyRequest(payload: payload, idToken: token) else {
            return fallback
        }

        let cleanReflection = response.reflection.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanReflection.isEmpty else {
            return fallback
        }

        let cleanFocus = response.suggestedFocus?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return JournalReflectionResult(
            reflection: cleanReflection,
            suggestedFocus: (cleanFocus?.isEmpty == false) ? cleanFocus : nil,
            isAIGenerated: true
        )
    }

    private func resolveIDToken() async -> String? {
        if let token = await tokenProvider(false),
           !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return token
        }
        await authBootstrap()
        if let retried = await tokenProvider(false),
           !retried.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return retried
        }
        return nil
    }

    private func performProxyRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        payload: RequestBody,
        idToken: String,
        allowRetryOn401: Bool = true,
        forceAppCheckRefresh: Bool = false
    ) async -> ResponseBody? {
        let endpoint = await endpointProvider()
        guard let bodyData = try? JSONEncoder().encode(payload) else {
            return nil
        }

        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = Self.requestTimeoutSeconds
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
        if let appCheckToken = await appCheckTokenProvider(forceAppCheckRefresh), !appCheckToken.isEmpty {
            urlRequest.setValue(appCheckToken, forHTTPHeaderField: "X-Firebase-AppCheck")
        }
        let installId = deviceInstallIdProvider().trimmingCharacters(in: .whitespacesAndNewlines)
        if !installId.isEmpty {
            urlRequest.setValue(installId, forHTTPHeaderField: "X-Device-Install-ID")
        }
        urlRequest.httpBody = bodyData

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse else { return nil }
            if httpResponse.statusCode == 401, allowRetryOn401 {
                let refreshed = (await tokenProvider(true))?.trimmingCharacters(in: .whitespacesAndNewlines)
                let nextToken: String
                if let refreshed, !refreshed.isEmpty {
                    nextToken = refreshed
                } else {
                    nextToken = idToken
                }
                return await performProxyRequest(
                    payload: payload,
                    idToken: nextToken,
                    allowRetryOn401: false,
                    forceAppCheckRefresh: true
                )
            }
            if httpResponse.statusCode == 429 {
                lastFallbackReason = "ai.quota_limit_notice"
                return nil
            }
            guard httpResponse.statusCode == 200 else {
                let err = NSError(
                    domain: "AIProxyService",
                    code: httpResponse.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "AI proxy returned HTTP \(httpResponse.statusCode)"]
                )
                AnalyticsManager.shared.record(error: err)
                return nil
            }
            return try JSONDecoder().decode(ResponseBody.self, from: data)
        } catch {
            if (error as? URLError)?.code != .cancelled {
                AnalyticsManager.shared.record(error: error)
            }
            return nil
        }
    }
}

private extension AIProxyService {
    struct BuildFlowRequestPayload: Encodable {
        let mode = "build_flow"
        let goal: String
        let focusZones: [String]
        let level: Int
        let durationMinutes: Int
        let includeBreathing: Bool
        let locale: String
        let allowedPoseKeys: [String]
        let allowedBreathKeys: [String]
    }

    struct BuildFlowCloudResponse: Decodable {
        let title: String
        let rationale: String
        let poseKeys: [String]
        let breathKey: String?
    }

    struct JournalEntryPayload: Encodable {
        let moodKey: String
        let excerpt: String
    }

    struct JournalReflectionPayload: Encodable {
        let mode = "journal_reflection"
        let locale: String
        let entries: [JournalEntryPayload]
    }

    struct JournalReflectionCloudResponse: Decodable {
        let reflection: String
        let suggestedFocus: String?
    }

    func offlineReflection(
        for entries: [(moodKey: String, text: String)],
        localeCode: String
    ) -> JournalReflectionResult {
        let rawMood = entries.first?.moodKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "calm"
        let latestMood = rawMood.replacingOccurrences(of: "mood.", with: "")
        let isRu = localeCode == "ru"
        let focus: String
        switch latestMood {
        case "stressed", "anxious", "tired":
            focus = isRu ? "Мягкое замедленное дыхание" : "Slow restorative breathing"
        case "energized", "strong", "focused":
            focus = isRu ? "Осознанный баланс и корпус" : "Grounded core and balance"
        case "relaxed":
            focus = isRu ? "Спокойное восстановление и выдох" : "Unhurried breath and release"
        case "happy":
            focus = isRu ? "Лёгкий поток благодарности" : "Open-hearted flow"
        default:
            focus = isRu ? "Плавная мобильность и покой" : "Gentle mobility and stillness"
        }
        let reflection = isRu
            ? "Каждая запись фиксирует ваш ритм и внимание к себе. Позвольте следующему выдоху быть чуть длиннее вдоха, без спешки и оценки."
            : "Each check-in builds quiet awareness of how your body and mind respond. Let your next practice move at the pace of a steady exhale."
        return JournalReflectionResult(reflection: reflection, suggestedFocus: focus, isAIGenerated: false)
    }

    nonisolated static func normalizedLocaleCode(_ raw: String) -> String {
        raw.lowercased().hasPrefix("ru") ? "ru" : "en"
    }

    nonisolated static func ensureAnonymousSignIn() async {
        await AnonymousAuthCoordinator.shared.ensureSignedIn()
    }

    nonisolated static func fetchFirebaseIDToken(forceRefresh: Bool) async -> String? {
        #if canImport(FirebaseAuth)
        guard let user = Auth.auth().currentUser else { return nil }
        return await withCheckedContinuation { continuation in
            user.getIDTokenForcingRefresh(forceRefresh) { token, _ in
                continuation.resume(returning: token)
            }
        }
        #else
        return nil
        #endif
    }

    nonisolated static func fetchAppCheckToken(forceRefresh: Bool) async -> String? {
        #if canImport(FirebaseAppCheck)
        do {
            let result = try await AppCheck.appCheck().token(forcingRefresh: forceRefresh)
            return result.token
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
