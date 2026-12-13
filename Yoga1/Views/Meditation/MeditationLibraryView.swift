internal import SwiftUI

/// Browse the meditation library: a daily featured pick, category filters and
/// a card for every meditation.
struct MeditationLibraryView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var category: MeditationCategory?
    @State private var animateBackground = false

    init() {}

    private var items: [Meditation] { MeditationLibrary.meditations(in: category) }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: animateBackground)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Find your calm")
                        .font(SanctuaryFont.serifDisplay(26))
                        .foregroundStyle(palette.textPrimary)
                        .padding(.horizontal, 4)

                    NavigationLink {
                        MeditationDetailView(meditation: MeditationLibrary.featured)
                    } label: {
                        FeaturedMeditationCard(meditation: MeditationLibrary.featured, palette: palette)
                    }
                    .buttonStyle(.tactile)

                    MeditationCategoryRow(selection: $category, palette: palette)

                    LazyVStack(spacing: 12) {
                        ForEach(items) { meditation in
                            NavigationLink {
                                MeditationDetailView(meditation: meditation)
                            } label: {
                                MeditationRowCard(meditation: meditation, palette: palette)
                            }
                            .buttonStyle(.tactile)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Meditation")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { animateBackground = true }
    }
}

private struct MeditationCategoryRow: View {
    @Binding var selection: MeditationCategory?
    let palette: SanctuaryPalette

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                MeditationCategoryChip(
                    title: L("med.cat.all"),
                    icon: "square.grid.2x2",
                    assetName: nil,
                    tint: palette.primaryAccent,
                    active: selection == nil,
                    palette: palette
                ) { selection = nil }

                ForEach(MeditationCategory.allCases) { cat in
                    MeditationCategoryChip(
                        title: cat.title,
                        icon: cat.icon,
                        assetName: "med_cat_\(cat.rawValue)",
                        tint: cat.tint,
                        active: selection == cat,
                        palette: palette
                    ) { selection = (selection == cat) ? nil : cat }
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private struct MeditationCategoryChip: View {
    let title: String
    let icon: String
    let assetName: String?
    let tint: Color
    let active: Bool
    let palette: SanctuaryPalette
    let action: () -> Void

    var body: some View {
        let forcesLightText = (tint == .indigo || tint == .purple || tint == .blue)
        let activeText: Color = forcesLightText ? .white : (palette.isDark ? .black : .white)
        Button(action: action) {
            HStack(spacing: 6) {
                if let assetName, let uiImage = UIImage(named: assetName) {
                    Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 18, height: 18).clipShape(Circle())
                } else {
                    Image(systemName: icon).font(.system(size: 13, weight: .bold))
                }
                Text(title)
            }
            .font(SanctuaryFont.roundedCaption(13))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(
                active ? AnyShapeStyle(tint.opacity(palette.isDark ? 0.90 : 0.95)) : AnyShapeStyle(palette.elevatedSurface.opacity(0.8)),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(active ? Color.clear : palette.border, lineWidth: 1))
            .foregroundStyle(active ? activeText : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}

private struct FeaturedMeditationCard: View {
    let meditation: Meditation
    let palette: SanctuaryPalette

    var body: some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"
        let tint = (meditation.gradient.first ?? palette.primaryAccent).opacity(palette.isDark ? 0.16 : 0.10)

        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Label(L("Today's pick"), systemImage: "sparkles")
                    .font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.primaryAccent)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(palette.primaryAccent.opacity(0.14), in: Capsule())
                Text(meditation.title).font(SanctuaryFont.serifTitle(22)).foregroundStyle(palette.textPrimary).multilineTextAlignment(.leading)
                Text(meditation.subtitle)
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 12) {
                    Label(L("%lld min", meditation.displayMinutes), systemImage: "clock")
                    Label(meditation.guided ? L("Guided") : L("Timer"), systemImage: meditation.guided ? "waveform" : "timer")
                }
                .font(SanctuaryFont.roundedCaption(11)).foregroundStyle(palette.textPrimary.opacity(0.85)).padding(.top, 2)
            }
            Spacer(minLength: 4)
            categoryArtwork(assetName: assetName)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 162, alignment: .leading)
        .sanctuaryGlass(cornerRadius: 26, tint: tint)
        .card3DTilt(maxTilt: 7.0, cornerRadius: 26.0, specularGlare: true)
    }

    @ViewBuilder
    private func categoryArtwork(assetName: String) -> some View {
        if let uiImage = UIImage(named: assetName) {
            Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 94, height: 94)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: meditation.gradient.map { $0.opacity(0.28) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 84, height: 84)
                Image(systemName: meditation.category.icon).font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: meditation.gradient, startPoint: .top, endPoint: .bottom))
            }
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
        }
    }
}

private struct MeditationRowCard: View {
    let meditation: Meditation
    let palette: SanctuaryPalette

    var body: some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"

        HStack(spacing: 14) {
            if let uiImage = UIImage(named: assetName) {
                Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(palette.border, lineWidth: 1))
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: meditation.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                    .overlay(Image(systemName: meditation.category.icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(.white))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(meditation.title).font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                Text(meditation.subtitle)
                    .font(SanctuaryFont.roundedBody(12))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Text(L("%lld min", meditation.displayMinutes)).font(SanctuaryFont.roundedCaption(13).monospacedDigit()).foregroundStyle(palette.primaryAccent)
                Image(systemName: meditation.guided ? "waveform" : "timer").font(.caption2).foregroundStyle(palette.textSecondary)
            }
        }
        .padding(14).sanctuaryGlass(cornerRadius: 20)
    }
}

struct MeditationDetailView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let meditation: Meditation
    @State private var selectedMinutes: Int
    @State private var showPlayer = false
    @State private var pulseOrb = false

    init(meditation: Meditation) {
        self.meditation = meditation
        _selectedMinutes = State(initialValue: meditation.guided ? meditation.guidedMinutes : (meditation.durationOptions.first ?? 10))
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            SanctuaryBackdropView(animate: true)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    meditationOrb(palette: palette)
                    VStack(spacing: 8) {
                        Text(meditation.title)
                            .font(SanctuaryFont.serifDisplay(28))
                            .foregroundStyle(palette.textPrimary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                        Text(meditation.subtitle)
                            .font(SanctuaryFont.roundedBody(14))
                            .foregroundStyle(palette.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                            .lineSpacing(4)
                    }
                    detailsCard(palette: palette)
                    if !meditation.guided { durationPicker(palette: palette) }
                    beginButton(palette: palette)
                }
                .padding(.horizontal, 20).padding(.vertical, 16)
            }
        }
        .toolbarColorScheme(palette.isDark ? .dark : .light, for: .navigationBar)
        .navigationTitle("Session Info").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showPlayer) { MeditationPlayerView(meditation: meditation, minutes: selectedMinutes) }
    }

    private func meditationOrb(palette: SanctuaryPalette) -> some View {
        let assetName = "med_cat_\(meditation.category.rawValue)"

        return ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: meditation.gradient.map { $0.opacity(palette.isDark ? 0.22 : 0.16) },
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 200, height: 200).scaleEffect(pulseOrb && !reduceMotion ? 1.12 : 0.96).blur(radius: 6)
            Circle()
                .stroke(
                    LinearGradient(colors: meditation.gradient.map { $0.opacity(0.35) }, startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1.5
                )
                .frame(width: 170, height: 170).scaleEffect(pulseOrb && !reduceMotion ? 1.07 : 0.98)
            if let uiImage = UIImage(named: assetName) {
                Image(uiImage: uiImage).resizable().scaledToFill().frame(width: 142, height: 142).clipShape(Circle())
                    .overlay(Circle().strokeBorder(palette.border, lineWidth: 1.5)).scaleEffect(pulseOrb && !reduceMotion ? 1.03 : 0.98)
            } else {
                Image(systemName: meditation.category.icon).font(.system(size: 66))
                    .foregroundStyle(LinearGradient(colors: meditation.gradient, startPoint: .top, endPoint: .bottom))
                    .shadow(color: meditation.gradient.first?.opacity(0.35) ?? .clear, radius: 10).scaleEffect(pulseOrb && !reduceMotion ? 1.03 : 0.98)
            }
        }
        .padding(.top, 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) { pulseOrb = true }
        }
    }

    private func detailsCard(palette: SanctuaryPalette) -> some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MEDITATION STYLE").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                    Label(meditation.guided ? "Guided Flow" : "Silent Timer", systemImage: meditation.guided ? "waveform" : "timer")
                        .font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("CATEGORY").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                    Label(meditation.category.title, systemImage: meditation.category.icon)
                        .font(SanctuaryFont.roundedTitle(15)).foregroundStyle(meditation.gradient.first ?? palette.primaryAccent)
                }
            }
            if meditation.guided {
                Divider().overlay(palette.border)
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("STAGES").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                        Text("\(meditation.segments.count) Steps").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.textPrimary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("XP REWARD").font(SanctuaryFont.roundedCaption(10)).foregroundStyle(palette.textSecondary)
                        Text("+\(meditation.displayMinutes * 15) XP").font(SanctuaryFont.roundedTitle(15)).foregroundStyle(palette.secondaryAccent)
                    }
                }
            }
        }
        .padding(20).sanctuaryGlass(cornerRadius: 24)
    }

    private func durationPicker(palette: SanctuaryPalette) -> some View {
        let activeForeground: Color = palette.isDark ? .black : .white
        let chipAnim: Animation? = reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)

        return VStack(spacing: 12) {
            Text("Choose session duration").font(SanctuaryFont.roundedCaption(13)).foregroundStyle(palette.textSecondary)
            HStack(spacing: 10) {
                ForEach(meditation.durationOptions, id: \.self) { mins in
                    let isActive = (selectedMinutes == mins)
                    Button {
                        withAnimation(chipAnim) { selectedMinutes = mins }
                        HapticsManager.shared.playLightImpact()
                    } label: {
                        Text(L("%lld min", mins)).font(SanctuaryFont.roundedTitle(14)).frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(isActive ? AnyShapeStyle(palette.primaryAccent) : AnyShapeStyle(palette.elevatedSurface.opacity(0.75)))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isActive ? Color.clear : palette.border, lineWidth: 1))
                            .foregroundStyle(isActive ? activeForeground : palette.textPrimary)
                    }.buttonStyle(.tactile)
                }
            }
        }
    }

    private func beginButton(palette: SanctuaryPalette) -> some View {
        Button { showPlayer = true } label: {
            Label("Begin Meditation", systemImage: "play.fill")
                .font(SanctuaryFont.roundedTitle(16)).foregroundStyle(palette.isDark ? .black : .white)
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .background(palette.primaryAccent, in: Capsule())
                .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
        }
        .buttonStyle(.tactile).padding(.top, 6).padding(.bottom, 16)
    }
}
