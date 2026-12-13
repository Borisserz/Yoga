import Foundation
import SwiftData

@Model
final class SessionRecordModel {
    var recordId: UUID
    var date: Date
    var durationMinutes: Int
    var poseKey: String?
    var programId: UUID?
    var accuracy: Double?
    var source: String

    init(
        recordId: UUID = UUID(),
        date: Date = Date(),
        durationMinutes: Int,
        poseKey: String? = nil,
        programId: UUID? = nil,
        accuracy: Double? = nil,
        source: String = "practice"
    ) {
        self.recordId = recordId
        self.date = date
        self.durationMinutes = durationMinutes
        self.poseKey = poseKey
        self.programId = programId
        self.accuracy = accuracy
        self.source = source
    }
}

@Model
final class JournalEntryModel {
    var entryId: UUID
    var date: Date
    var text: String
    var moodKey: String
    var aiReflection: String?

    init(
        entryId: UUID = UUID(),
        date: Date = Date(),
        text: String,
        moodKey: String = "mood.calm",
        aiReflection: String? = nil
    ) {
        self.entryId = entryId
        self.date = date
        self.text = text
        self.moodKey = moodKey
        self.aiReflection = aiReflection
    }
}

@Model
final class CustomFlowModel {
    var flowId: UUID
    var title: String
    var poseKeys: [String]
    var breathKey: String?
    var totalMinutes: Int
    var createdAt: Date
    var isAIGenerated: Bool

    init(
        flowId: UUID = UUID(),
        title: String,
        poseKeys: [String],
        breathKey: String? = nil,
        totalMinutes: Int,
        createdAt: Date = Date(),
        isAIGenerated: Bool = false
    ) {
        self.flowId = flowId
        self.title = title
        self.poseKeys = poseKeys
        self.breathKey = breathKey
        self.totalMinutes = totalMinutes
        self.createdAt = createdAt
        self.isAIGenerated = isAIGenerated
    }
}

@Model
final class SanctuaryStateModel {
    var stage: Int
    var gardenXP: Int
    var selectedDecorIds: [String]
    var seasonTheme: String

    init(
        stage: Int = 1,
        gardenXP: Int = 0,
        selectedDecorIds: [String] = [],
        seasonTheme: String = "auto"
    ) {
        self.stage = stage
        self.gardenXP = gardenXP
        self.selectedDecorIds = selectedDecorIds
        self.seasonTheme = seasonTheme
    }
}

enum YogaModelContainer {
    static let models: [any PersistentModel.Type] = [
        YogaCourse.self,
        CourseDay.self,
        SessionRecordModel.self,
        JournalEntryModel.self,
        CustomFlowModel.self,
        SanctuaryStateModel.self
    ]

    static func makeSchema() -> Schema {
        Schema(models)
    }

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let config = ModelConfiguration(schema: makeSchema(), isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: makeSchema(), configurations: [config])
    }
}
