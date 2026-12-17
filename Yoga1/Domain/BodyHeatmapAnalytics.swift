import Foundation

/// Aggregated practice volume and normalized heat intensity for a single `BodyFocusZone` over 7 days.
nonisolated struct BodyZoneLoad: Identifiable, Equatable, Sendable {
    let zone: BodyFocusZone
    let sessionHits: Int
    let minutes: Int
    let normalizedIntensity: Double

    var id: BodyFocusZone { zone }
}

/// Seven-day summary across all body focus zones for `YogaBodyMapView` and `JournalView`.
nonisolated struct WeeklyBodyHeatmapSummary: Equatable, Sendable {
    let loadsByZone: [BodyFocusZone: BodyZoneLoad]
    let totalActiveZones: Int
    let dominantZone: BodyFocusZone?
    let neglectedZones: [BodyFocusZone]

    func load(for zone: BodyFocusZone) -> BodyZoneLoad {
        loadsByZone[zone] ?? BodyZoneLoad(zone: zone, sessionHits: 0, minutes: 0, normalizedIntensity: 0)
    }
}

/// Computes 7-day anatomical focus zone heatmaps from persisted `SessionRecord` entries.
enum BodyHeatmapAnalytics {
    nonisolated static let windowDays = 7

    @MainActor
    static func compute(
        sessions: [SessionRecord],
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> WeeklyBodyHeatmapSummary {
        let lookup = FlowBuilderEngine.posesByKey.mapValues(\.focusZones)
        return compute(
            sessions: sessions,
            referenceDate: referenceDate,
            calendar: calendar,
            zonesByPoseKey: lookup
        )
    }

    nonisolated static func compute(
        sessions: [SessionRecord],
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        zonesByPoseKey: [String: Set<BodyFocusZone>]
    ) -> WeeklyBodyHeatmapSummary {
        let endDay = calendar.startOfDay(for: referenceDate)
        let startDay = calendar.date(byAdding: .day, value: -(windowDays - 1), to: endDay) ?? endDay
        let endExclusive = calendar.date(byAdding: .day, value: 1, to: endDay) ?? referenceDate

        var hitsByZone: [BodyFocusZone: Int] = [:]
        var minutesByZone: [BodyFocusZone: Int] = [:]

        for session in sessions {
            guard session.date >= startDay, session.date < endExclusive else { continue }

            var keys: [String] = []
            if let poseKeys = session.poseKeys, !poseKeys.isEmpty {
                keys.append(contentsOf: poseKeys)
            }
            if let poseKey = session.poseKey, !keys.contains(poseKey) {
                keys.append(poseKey)
            }

            var sessionZones = Set<BodyFocusZone>()
            for key in keys {
                if let mapped = zonesByPoseKey[key] {
                    sessionZones.formUnion(mapped)
                }
            }
            if sessionZones.isEmpty {
                sessionZones.insert(.calm)
            }

            let sessionMinutes = max(0, session.durationMinutes)
            let sharedMinutes = sessionMinutes > 0
                ? max(1, Int((Double(sessionMinutes) / Double(sessionZones.count)).rounded()))
                : 0

            for zone in sessionZones {
                hitsByZone[zone, default: 0] += 1
                minutesByZone[zone, default: 0] += sharedMinutes
            }
        }

        let maxHits = hitsByZone.values.max() ?? 0
        var loadsByZone: [BodyFocusZone: BodyZoneLoad] = [:]
        for zone in BodyFocusZone.allCases {
            let hits = hitsByZone[zone, default: 0]
            let mins = minutesByZone[zone, default: 0]
            let intensity = maxHits > 0 ? min(1.0, max(0.0, Double(hits) / Double(maxHits))) : 0.0
            loadsByZone[zone] = BodyZoneLoad(
                zone: zone,
                sessionHits: hits,
                minutes: mins,
                normalizedIntensity: intensity
            )
        }

        let activeLoads = BodyFocusZone.allCases
            .map { loadsByZone[$0]! }
            .filter { $0.sessionHits > 0 }

        let dominantZone = activeLoads.max { lhs, rhs in
            if lhs.sessionHits != rhs.sessionHits {
                return lhs.sessionHits < rhs.sessionHits
            }
            if lhs.minutes != rhs.minutes {
                return lhs.minutes < rhs.minutes
            }
            return lhs.zone.rawValue > rhs.zone.rawValue
        }?.zone

        let physicalOrder: [BodyFocusZone] = [.back, .neck, .shoulders, .core, .hips, .hamstrings]
        let neglectedZones = physicalOrder.filter { (hitsByZone[$0] ?? 0) == 0 }

        return WeeklyBodyHeatmapSummary(
            loadsByZone: loadsByZone,
            totalActiveZones: activeLoads.count,
            dominantZone: dominantZone,
            neglectedZones: neglectedZones
        )
    }
}
