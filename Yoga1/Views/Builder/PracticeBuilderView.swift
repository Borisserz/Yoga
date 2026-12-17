internal import SwiftUI
import SwiftData

private enum BuilderLaunch: Identifiable {
    case guided(DailyPlan)
    case aiCamera(DailyPlan)

    var id: String {
        let prefix: String
        let plan: DailyPlan
        switch self {
        case .guided(let item):
            prefix = "guided"
            plan = item
        case .aiCamera(let item):
            prefix = "camera"
            plan = item
        }
        let poseKeyPath = plan.poses.map(\.key).joined(separator: ",")
        return "\(prefix)-\(plan.title)-\(poseKeyPath)"
    }
}

/// Interactive custom flow builder supporting deterministic offline sequencing
/// and optional privacy-first Cloud AI generation.
struct PracticeBuilderView: View {
    @Environment(AppState.self) private var app
    @Environment(ThemeManager.self) private var themeManager
    @Environment(AIProxyService.self) private var aiProxy
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \CustomFlowModel.createdAt, order: .reverse) private var savedFlows: [CustomFlowModel]

    let showsCloseButton: Bool

    @State private var selectedGoal: FlowGoal = .mobility
    @State private var selectedZones: Set<BodyFocusZone> = []
    @State private var durationMinutes: Double = 15
    @State private var level: Int = 1
    @State private var includeBreathing = true
    @State private var useCloudAI = false
    @State private var isGenerating = false
    @State private var generatedPlan: GeneratedFlowPlan?
    @State private var activeLaunch: BuilderLaunch?
    @State private var showAIConsent = false
    @State private var animateBackground = false
    @State private var isScreenVisible = false
    @State private var hasInitialized = false
    @State private var networkMonitor = NetworkMonitor.shared
    @State private var generateTask: Task<Void, Never>?

    init(showsCloseButton: Bool = false) {
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    BuilderGoalSelectorCard(selectedGoal: $selectedGoal, palette: palette)
                    BuilderFocusZonesCard(
                        selectedZones: $selectedZones,
                        palette: palette,
                        isVisible: isScreenVisible && activeLaunch == nil && !showAIConsent
                    )
                    BuilderParametersCard(
                        durationMinutes: $durationMinutes,
                        level: $level,
                        includeBreathing: $includeBreathing,
                        useCloudAI: $useCloudAI,
                        hasCloudConsent: aiProxy.hasCloudAIConsent,
                        palette: palette,
                        onRequestConsent: { showAIConsent = true }
                    )
                    BuilderGenerateButton(isGenerating: isGenerating, palette: palette) {
                        generateTask?.cancel()
                        generateTask = Task { await generateFlow() }
                    }

                    if !networkMonitor.isConnected && useCloudAI {
                        HStack(spacing: 8) {
                            Image(systemName: "wifi.slash")
                                .foregroundStyle(palette.secondaryAccent)
                            Text("Offline — Smart Offline mode ready")
                                .font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.9), in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                    }

                    if let noticeKey = aiProxy.lastFallbackReason, !noticeKey.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(palette.secondaryAccent)
                            Text(LocalizedStringKey(noticeKey))
                                .font(SanctuaryFont.roundedCaption(12))
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(palette.elevatedSurface.opacity(palette.isDark ? 0.65 : 0.9), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
                    }

                    if let generatedPlan {
                        let isPlanSaved = savedFlows.contains { $0.flowId == generatedPlan.id }
                        BuilderGeneratedFlowPreviewCard(
                            plan: generatedPlan,
                            isSaved: isPlanSaved,
                            palette: palette,
                            onSave: { saveFlow(generatedPlan) },
                            onStart: { startPractice(generatedPlan) },
                            onStartAICamera: { startCameraFlow(generatedPlan) }
                        )
                    }

                    BuilderSavedFlowsSection(
                        flows: savedFlows,
                        palette: palette,
                        onPlay: { flow in
                            startPractice(GeneratedFlowPlan.fromSwiftDataModel(flow))
                        },
                        onStartAICamera: { flow in
                            startCameraFlow(GeneratedFlowPlan.fromSwiftDataModel(flow))
                        },
                        onDelete: { flow in
                            deleteFlow(flow)
                        }
                    )
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .navigationTitle("Practice Builder")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        HapticsManager.shared.playLightImpact()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .sheet(isPresented: $showAIConsent) {
            AIConsentSheet()
        }
        .onChange(of: aiProxy.hasCloudAIConsent) { _, granted in
            useCloudAI = granted
        }
        .fullScreenCover(item: $activeLaunch) { launch in
            switch launch {
            case .guided(let plan):
                GuidedSessionView(plan: plan)
            case .aiCamera(let plan):
                AICameraSessionView(flowPoses: plan.poses, flowTitle: plan.title)
            }
        }
        .onAppear {
            animateBackground = !reduceMotion
            isScreenVisible = true
            if !hasInitialized {
                hasInitialized = true
                level = AdaptivePlanEngine.level(for: app.onboardingLevelKey)
                useCloudAI = aiProxy.hasCloudAIConsent
            }
        }
        .onDisappear {
            animateBackground = false
            isScreenVisible = false
            generateTask?.cancel()
            generateTask = nil
        }
    }

    private func generateFlow() async {
        guard !isGenerating else { return }
        isGenerating = true
        HapticsManager.shared.playLightImpact()
        let request = FlowBuilderRequest(
            goal: selectedGoal,
            focusZones: selectedZones,
            level: level,
            durationMinutes: Int(durationMinutes),
            includeBreathing: includeBreathing
        )
        let plan = await aiProxy.buildFlow(
            request: request,
            preferCloud: useCloudAI && aiProxy.hasCloudAIConsent
        )
        guard !Task.isCancelled else {
            isGenerating = false
            return
        }
        let anim: Animation? = reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.8)
        withAnimation(anim) {
            generatedPlan = plan
        }
        isGenerating = false
        HapticsManager.shared.playSuccess()
    }

    private func saveFlow(_ plan: GeneratedFlowPlan) {
        guard !savedFlows.contains(where: { $0.flowId == plan.id }) else { return }
        modelContext.insert(plan.makeSwiftDataModel())
        try? modelContext.save()
        HapticsManager.shared.playSuccess()
    }

    private func startPractice(_ plan: GeneratedFlowPlan) {
        let daily = plan.toDailyPlan()
        guard !daily.poses.isEmpty else { return }
        HapticsManager.shared.playLightImpact()
        activeLaunch = .guided(daily)
    }

    private func startCameraFlow(_ plan: GeneratedFlowPlan) {
        let daily = plan.toDailyPlan()
        guard !daily.poses.isEmpty else { return }
        HapticsManager.shared.playLightImpact()
        activeLaunch = .aiCamera(daily)
    }

    private func deleteFlow(_ flow: CustomFlowModel) {
        modelContext.delete(flow)
        try? modelContext.save()
        HapticsManager.shared.playLightImpact()
    }
}

#Preview {
    NavigationStack {
        PracticeBuilderView()
    }
    .environment(AppState())
    .environment(ThemeManager.shared)
    .environment(YogaAudioEngine.shared)
    .environment(AIProxyService.shared)
    .modelContainer(for: CustomFlowModel.self, inMemory: true)
}
