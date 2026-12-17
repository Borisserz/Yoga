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
            HStack(spacing: 8) {
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(palette.primaryAccent)
                Text("Practice Goal")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(FlowGoal.allCases) { goal in
                    goalChip(goal)
                }
            }

            Text(selectedGoal.localizedSubtitle)
                .font(SanctuaryFont.roundedBody(12))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func goalChip(_ goal: FlowGoal) -> some View {
        let isSelected = selectedGoal == goal
        let activeFg: Color = palette.isDark ? .black : .white

        return Button {
            let anim: Animation? = reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.78)
            withAnimation(anim) { selectedGoal = goal }
            HapticsManager.shared.playLightImpact()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: goal.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                Text(goal.localizedTitle)
                    .font(SanctuaryFont.roundedTitle(13))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? activeFg : palette.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(
                    isSelected
                        ? AnyShapeStyle(palette.primaryAccent)
                        : AnyShapeStyle(palette.elevatedSurface.opacity(palette.isDark ? 0.58 : 0.78))
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.tactile)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Focus Zones Multi-Select

struct BuilderFocusZonesCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedZones: Set<BodyFocusZone>
    let palette: SanctuaryPalette
    var isVisible: Bool = true

    private let columns = [
        GridItem(.adaptive(minimum: 102), spacing: 8)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Focus Zones")
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                if selectedZones.isEmpty {
                    Text("Optional")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.textSecondary)
                } else {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            selectedZones.removeAll()
                        }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        Text("Clear")
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.secondaryAccent)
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
                height: 272,
                isVisible: isVisible
            )

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(BodyFocusZone.allCases) { zone in
                    zoneChip(zone)
                }
            }
        }
        .padding(18)
        .sanctuaryCard(cornerRadius: SanctuaryRadius.card)
    }

    private func zoneChip(_ zone: BodyFocusZone) -> some View {
        let isSelected = selectedZones.contains(zone)
        let activeFg: Color = palette.isDark ? .black : .white

        return Button {
            let anim: Animation? = reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.8)
            withAnimation(anim) {
                if isSelected { selectedZones.remove(zone) } else { selectedZones.insert(zone) }
            }
            HapticsManager.shared.playLightImpact()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol(for: zone))
                    .font(.system(size: 12, weight: .semibold))
                Text(FlowBuilderEngine.focusZoneLabel(zone))
                    .font(SanctuaryFont.roundedCaption(12))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
            .foregroundStyle(isSelected ? activeFg : palette.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                Capsule().fill(
                    isSelected
                        ? AnyShapeStyle(palette.secondaryAccent)
                        : AnyShapeStyle(palette.elevatedSurface.opacity(palette.isDark ? 0.58 : 0.78))
                )
            )
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1))
        }
        .buttonStyle(.tactile)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func symbol(for zone: BodyFocusZone) -> String {
        switch zone {
        case .back: return "figure.strengthtraining.functional"
        case .neck: return "person.bust"
        case .hips: return "figure.flexibility"
        case .shoulders: return "figure.arms.open"
        case .core: return "flame.fill"
        case .hamstrings: return "figure.walk"
        case .calm: return "leaf.fill"
        }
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
                        .font(SanctuaryFont.roundedTitle(14))
                        .foregroundStyle(palette.textPrimary)
                    Text("Pair sequence with guided breathwork")
                        .font(SanctuaryFont.roundedBody(12))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .tint(palette.primaryAccent)
            Divider().overlay(palette.border)
            engineSection
        }
        .padding(18)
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
                            .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                            .foregroundStyle(isSelected ? (palette.isDark ? Color.black : Color.white) : palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(isSelected ? palette.primaryAccent : palette.elevatedSurface.opacity(0.75))
                            )
                            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.tactile)
                }
            }
        }
    }

    private var levelSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Level")
                .font(SanctuaryFont.roundedTitle(14))
                .foregroundStyle(palette.textPrimary)
            Picker("Level", selection: $level) {
                ForEach(levels, id: \.value) { item in
                    Text(L(item.key)).tag(item.value)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var engineSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Generation Engine")
                    .font(SanctuaryFont.roundedTitle(14))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button(action: onRequestConsent) {
                    Label("Privacy", systemImage: "lock.shield")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(palette.primaryAccent)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                engineOption(title: "Smart Offline", icon: "cpu", active: !useCloudAI) {
                    useCloudAI = false
                    HapticsManager.shared.playLightImpact()
                }
                engineOption(title: "Cloud AI", icon: "sparkles", active: useCloudAI) {
                    HapticsManager.shared.playLightImpact()
                    if hasCloudConsent {
                        useCloudAI = true
                    } else {
                        onRequestConsent()
                    }
                }
            }
        }
    }

    private func engineOption(title: LocalizedStringKey, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        let activeFg: Color = palette.isDark ? .black : .white

        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(SanctuaryFont.roundedTitle(13))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(active ? activeFg : palette.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(
                    active
                        ? AnyShapeStyle(palette.primaryAccent)
                        : AnyShapeStyle(palette.elevatedSurface.opacity(palette.isDark ? 0.58 : 0.78))
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(active ? Color.clear : palette.border, lineWidth: 1)
            )
        }
        .buttonStyle(.tactile)
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }
}

// MARK: - Generate CTA

struct BuilderGenerateButton: View {
    let isGenerating: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let fg: Color = palette.isDark ? .black : .white

        Button(action: action) {
            HStack(spacing: 10) {
                if isGenerating {
                    ProgressView()
                        .tint(fg)
                    Text("Generating...")
                } else {
                    Image(systemName: "wand.and.stars")
                    Text("Generate Practice")
                }
            }
            .font(SanctuaryFont.roundedTitle(16))
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [palette.primaryAccent, palette.secondaryAccent.opacity(0.9)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .shadow(color: palette.primaryAccent.opacity(palette.isDark ? 0.34 : 0.22), radius: 10, y: 4)
        }
        .disabled(isGenerating)
        .buttonStyle(.tactile)
    }
}
