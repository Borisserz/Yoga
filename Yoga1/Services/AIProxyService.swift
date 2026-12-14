import Foundation
import Observation

#if canImport(FirebaseAuth)
import FirebaseAuth
#endif

/// Privacy-first client for the Firebase `yogaAiProxy` Cloud Function.
///
/// Requires explicit user opt-in (`hasCloudAIConsent`), sends only anonymized
/// practice preferences or short mood excerpts, and silently falls back to
/// deterministic local engines on any network, auth, quota, or validation issue.
@MainActor
@Observable
final class AIProxyService {
    static let shared = AIProxyService()

    nonisolated static let consentDefaultsKey = "yoga_ai_cloud_consent_v1"
    nonisolated static let allowedHost = "us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net"
    nonisolated static let defaultEndpointURLString = "https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxy"
    private static let requestTimeoutSeconds: TimeInterval = 12

    struct JournalReflectionResult: Equatable, Sendable {
        let reflection: String
        let suggestedFocus: String?
        let isAIGenerated: Bool
    }

    private struct BuildFlowRequestPayload: Encodable {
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

    private struct BuildFlowCloudResponse: Decodable {
        let title: String
        let rationale: String
        let poseKeys: [String]
        let breathKey: String?
    }

    private struct JournalEntryPayload: Encodable {
        let moodKey: String
        let excerpt: String
    }

    private struct JournalReflectionPayload: Encodable {
        let mode = "journal_reflection"
        let locale: String
        let entries: [JournalEntryPayload]
    }

    private struct JournalReflectionCloudResponse: Decodable {
        let reflection: String
        let suggestedFocus: String?
    }

    private let defaults: UserDefaults
    private let session: URLSession
    private let endpointProvider: @Sendable () async -> URL
    private let tokenProvider: @Sendable () async -> String?

    var hasCloudAIConsent: Bool {
        didSet {
            defaults.set(hasCloudAIConsent, forKey: Self.consentDefaultsKey)
        }
    }

    init(
        defaults: UserDefaults = .standard,
        session: URLSession = .shared,
        endpointProvider: (@Sendable () async -> URL)? = nil,
        tokenProvider: (@Sendable () async -> String?)? = nil
    ) {
        self.defaults = defaults
        self.session = session
        self.hasCloudAIConsent = defaults.bool(forKey: Self.consentDefaultsKey)
        self.endpointProvider = endpointProvider ?? {
            let override = await RemoteConfigManager.shared.aiProxyURLString
            return Self.validatedEndpoint(from: override)
        }
        self.tokenProvider = tokenProvider ?? {
            await Self.fetchFirebaseIDToken()
        }
    }

    nonisolated deinit {}

    nonisolated static func validatedEndpoint(from overrideURLString: String) -> URL {
        let trimmed = overrideURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty,
           let components = URLComponents(string: trimmed),
           components.scheme?.lowercased() == "https",
           components.host?.lowercased() == allowedHost,
           components.port == nil,
           components.user == nil,
           components.password == nil,
           !components.path.isEmpty,
           components.path != "/",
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
        guard preferCloud, hasCloudAIConsent else {
            return FlowBuilderEngine.build(request: request)
        }

        guard let token = await tokenProvider(), !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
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
            locale: Self.normalizedLocaleCode(Locale.current.language.languageCode?.identifier ?? "en"),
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
        localeCode: String = Locale.current.language.languageCode?.identifier ?? "en"
    ) async -> JournalReflectionResult {
        let normalizedLocale = Self.normalizedLocaleCode(localeCode)
        let fallback = offlineReflection(for: entries, localeCode: normalizedLocale)

        guard hasCloudAIConsent, !entries.isEmpty else {
            return fallback
        }

        guard let token = await tokenProvider(), !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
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

    private func performProxyRequest<RequestBody: Encodable, ResponseBody: Decodable>(
        payload: RequestBody,
        idToken: String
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
        urlRequest.httpBody = bodyData

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }
            return try JSONDecoder().decode(ResponseBody.self, from: data)
        } catch {
            return nil
        }
    }

    private func offlineReflection(
        for entries: [(moodKey: String, text: String)],
        localeCode: String
    ) -> JournalReflectionResult {
        let latestMood = entries.first?.moodKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "calm"

        if localeCode == "ru" {
            let focus: String
            switch latestMood {
            case "stressed", "anxious", "tired":
                focus = "Мягкое замедленное дыхание"
            case "energized", "strong", "focused":
                focus = "Осознанный баланс и корпус"
            default:
                focus = "Плавная мобильность и покой"
            }
            return JournalReflectionResult(
                reflection: "Каждая запись фиксирует ваш ритм и внимание к себе. Позвольте следующему выдоху быть чуть длиннее вдоха, без спешки и оценки.",
                suggestedFocus: focus,
                isAIGenerated: false
            )
        }

        let focus: String
        switch latestMood {
        case "stressed", "anxious", "tired":
            focus = "Slow restorative breathing"
        case "energized", "strong", "focused":
            focus = "Grounded core and balance"
        default:
            focus = "Gentle mobility and stillness"
        }
        return JournalReflectionResult(
            reflection: "Each check-in builds quiet awareness of how your body and mind respond. Let your next practice move at the pace of a steady exhale.",
            suggestedFocus: focus,
            isAIGenerated: false
        )
    }

    nonisolated private static func normalizedLocaleCode(_ raw: String) -> String {
        raw.lowercased().hasPrefix("ru") ? "ru" : "en"
    }

    nonisolated private static func fetchFirebaseIDToken() async -> String? {
        #if canImport(FirebaseAuth)
        guard let user = Auth.auth().currentUser else {
            return nil
        }
        return await withCheckedContinuation { continuation in
            user.getIDToken { token, _ in
                continuation.resume(returning: token)
            }
        }
        #else
        return nil
        #endif
    }
}
