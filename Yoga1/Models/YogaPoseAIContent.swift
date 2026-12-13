import Foundation

struct AIPoseAnalysisData: Hashable {
    let technique: String
    let pros: [String]
    let cons: [String]
    let targetedMuscles: [String]
    let aiTip: String
}

struct AICategoryAnalysisData: Hashable {
    let description: String
    let technique: String
    let posesOverview: String
}

enum YogaPoseAIContent {
    static func getAnalysis(for key: String) -> AIPoseAnalysisData {
        // Content dictionaries stay bilingual for now; English is the default/fallback.
        // UI chrome titles are localized via String Catalog in AIPoseGuideView.
        if Locale.current.language.languageCode?.identifier == "ru" {
            return ruData[key] ?? defaultRu(key)
        }
        return enData[key] ?? defaultEn(key)
    }

    static func getCategoryAnalysis(for category: PoseCategory) -> AICategoryAnalysisData {
        if Locale.current.language.languageCode?.identifier == "ru" {
            return ruCategoryData[category] ?? defaultRuCategory()
        }
        return enCategoryData[category] ?? defaultEnCategory()
    }

    private static func defaultEn(_ key: String) -> AIPoseAnalysisData {
        AIPoseAnalysisData(
            technique: "Align your body carefully. Keep your breath steady " +
                "and focus on maintaining stability and length through the spine.",
            pros: ["Improves body awareness", "Increases strength and flexibility", "Promotes mindful breathing"],
            cons: ["Recent injuries to active joints", "Listen to your body and stop if you feel sharp pain"],
            targetedMuscles: ["Core", "Spine"],
            aiTip: "Focus on slow, deep exhalations to deepen the stretch or hold."
        )
    }

    private static func defaultRu(_ key: String) -> AIPoseAnalysisData {
        AIPoseAnalysisData(
            technique: "Тщательно выравнивайте тело. Поддерживайте ровное дыхание " +
                "и сфокусируйтесь на стабильности и вытяжении позвоночника.",
            pros: ["Улучшает осознанность тела", "Увеличивает силу и гибкость", "Способствует осознанному дыханию"],
            cons: ["Недавние травмы задействованных суставов", "Слушайте свое тело и прекращайте при острой боли"],
            targetedMuscles: ["Кор", "Позвоночник"],
            aiTip: "Фокусируйтесь на медленном, глубоком выдохе, чтобы углубить растяжку или удержание."
        )
    }

    private static func defaultEnCategory() -> AICategoryAnalysisData {
        AICategoryAnalysisData(
            description: "Practice category focused on enhancing your yoga journey.",
            technique: "Focus on breath synchronization and correct alignment in all poses.",
            posesOverview: "A curated sequence of poses representing this practice style."
        )
    }

    private static func defaultRuCategory() -> AICategoryAnalysisData {
        AICategoryAnalysisData(
            description: "Категория практики, направленная на совершенствование вашей йоги.",
            technique: "Фокусируйтесь на синхронизации дыхания и корректном выравнивании во всех асанах.",
            posesOverview: "Курируемая последовательность асан, представляющая данный стиль практики."
        )
    }
}
