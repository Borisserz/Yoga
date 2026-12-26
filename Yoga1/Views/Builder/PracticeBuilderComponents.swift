internal import SwiftUI
import SwiftData

// MARK: - Goal Selector

struct BuilderGoalSelectorCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedGoal: FlowGoal
    let palette: SanctuaryPalette

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Practice Goal")
                .font(SanctuaryFont.sectionTitle)
                .foregroundStyle(palette.textPrimary)

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(FlowGoal.allCases) { goal in
                    goalChip(goal)
                }
            }

            Text(selectedGoal.localizedSubtitle)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func goalChip(_ goal: FlowGoal) -> some View {
        let isSelected = selectedGoal == goal

        return Button {
            let anim = SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)
            withAnimation(anim) { selectedGoal = goal }
            HapticsManager.shared.playSelection()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: goal.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                Text(goal.localizedTitle)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? palette.onPrimaryAccent : palette.textPrimary)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: SanctuaryRadius.inset, style: .continuous)
                    .fill(isSelected ? palette.primaryAccent : palette.subtleFill)
            )
        }
        .buttonStyle(.tactile)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Focus Zones Multi-Select (Single Source of Truth: Balance Lotus Only, Zero Duplication)

struct BuilderFocusZonesCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedZones: Set<BodyFocusZone>
    let palette: SanctuaryPalette
    var isVisible: Bool = true

    private var selectedSummary: String {
        BalanceLotusGeometry.orderedZones
            .filter { selectedZones.contains($0) }
            .map { FlowBuilderEngine.focusZoneLabel($0) }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Focus Zones")
                    .font(SanctuaryFont.sectionTitle)
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if selectedZones.isEmpty {
                    Text("Optional")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                } else {
                    Button {
                        withAnimation(SanctuaryMotion.resolved(SanctuaryMotion.snappy, reduceMotion: reduceMotion)) {
                            selectedZones.removeAll()
                        }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        Text("Clear")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(palette.primaryAccent)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(.plain)
                }
            }

            YogaBodyMapView(
                mode: .selector(selected: selectedZones) { zone in
                    if selectedZones.contains(zone) {
                        selectedZones.remove(zone)
                    } else {
                        selectedZones.insert(zone)
                    }
                },
                palette: palette,
                height: 280,
                isVisible: isVisible
            )

            if !selectedZones.isEmpty {
                Text(selectedSummary)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }
}

// MARK: - Parameters & Engine Card

struct BuilderParametersCard: View {
    @Binding var durationMinutes: Double
    @Binding var level: Int
    @Binding var includeBreathing: Bool
    @Binding var useCloudAI: Bool
    let hasCloudConsent: Bool
    let palette: SanctuaryPalette
    let onRequestConsent: () -> Void

    private let levels: [(value: Int, key: String)] = [
        (1, "onb.level.beginner"),
        (2, "onb.level.intermediate"),
        (3, "onb.level.advanced")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            durationSection
            Divider().overlay(palette.border)
            levelSection
            Divider().overlay(palette.border)
            Toggle(isOn: $includeBreathing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Breathing Finale")
                        .font(.headline)
                        .foregroundStyle(palette.textPrimary)
                    Text("Pair sequence with guided breathwork")
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .tint(palette.primaryAccent)
            Divider().overlay(palette.border)
            engineSection
        }
        .padding(16)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private var intDurationBinding: Binding<Int> {
        Binding(
            get: { SanctuaryTapeRuler.snappedValue(raw: Int(durationMinutes.rounded()), in: 5...45) },
            set: { newValue in durationMinutes = Double(newValue) }
        )
    }

    private let durationPresets = [10, 15, 25, 35]

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SanctuaryTapeRuler(
                title: "Session Duration",
                unit: "min",
                range: 5...45,
                step: 1,
                value: intDurationBinding,
                palette: palette
            )

            HStack(spacing: 8) {
                ForEach(durationPresets, id: \.self) { preset in
                    let isSelected = Int(durationMinutes.rounded()) == preset
                    Button {
                        HapticsManager.shared.playSelection()
                        durationMinutes = Double(preset)
                    } label: {
                        Text(L("%lld min", preset))
                            .font(.system(.footnote, design: .rounded).weight(.medium).monospacedDigit())
                            .foregroundStyle(isSelected ? palette.onPrimaryAccent : palette.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(
                                Capsule().fill(isSelected ? palette.primaryAccent : palette.subtleFill)
                            )
                    }
                    .buttonStyle(.tactile)
                }
            }
        }
    }

    private var levelSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Level")
                .font(.headline)
                .foregroundStyle(palette.textPrimary)
            Picker("Level", selection: $level) {
                ForEach(levels, id: \.value) { item in
                    Text(L(item.key)).tag(item.value)
                }
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: level)
        }
    }

    private var engineSelectionBinding: Binding<Bool> {
        Binding(
            get: { useCloudAI },
            set: { wantsCloud in
                if wantsCloud {
                    if hasCloudConsent {
                        useCloudAI = true
                    } else {
                        onRequestConsent()
                    }
                } else {
                    useCloudAI = false
                }
            }
        )
    }

    private var engineSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Generation Engine")
                    .font(.headline)
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button(action: onRequestConsent) {
                    Label("Privacy", systemImage: "lock.shield")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.primaryAccent)
                }
                .buttonStyle(.plain)
            }

            Picker("Generation Engine", selection: engineSelectionBinding) {
                Text("Smart Offline").tag(false)
                Text("Cloud AI").tag(true)
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: useCloudAI)
        }
    }
}

// MARK: - Generate CTA (Flat Solid Primary Accent)

struct BuilderGenerateButton: View {
    let isGenerating: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isGenerating {
                    ProgressView()
                        .tint(palette.onPrimaryAccent)
                    Text("Generating...")
                } else {
                    Image(systemName: "wand.and.stars")
                    Text("Generate Practice")
                }
            }
            .font(.headline)
            .foregroundStyle(palette.onPrimaryAccent)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
            .background(palette.primaryAccent, in: Capsule())
        }
        .disabled(isGenerating)
        .buttonStyle(.tactile)
    }
}
