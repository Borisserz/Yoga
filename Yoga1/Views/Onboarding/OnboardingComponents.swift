internal import SwiftUI

// MARK: - Step Indicators

struct LevelIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepAngle: Double = -90
    @State private var pulseAxis = false
    var body: some View {
        ZStack {
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.18), .white.opacity(0.02), .mint.opacity(0.15), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 4
                )
                .frame(width: 104, height: 104).shadow(color: .black.opacity(0.3), radius: 6, y: 3)
            Circle().fill(Color.black.opacity(0.45)).frame(width: 96, height: 96)
            ForEach(0..<12) { i in
                Rectangle().fill(Color.white.opacity(i % 3 == 0 ? 0.35 : 0.15))
                    .frame(width: 2, height: i % 3 == 0 ? 8 : 4).offset(y: -42).rotationEffect(.degrees(Double(i) * 30))
            }
            Rectangle().fill(LinearGradient(colors: [.mint, .teal], startPoint: .top, endPoint: .bottom))
                .frame(width: 3, height: 38).offset(y: -19).rotationEffect(.degrees(sweepAngle)).shadow(color: .mint.opacity(0.4), radius: 4)
            Circle().fill(Color.mint).frame(width: 10, height: 10).overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                .scaleEffect(pulseAxis ? 1.2 : 0.9).shadow(color: .mint.opacity(0.6), radius: 6)
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { sweepAngle = 90 }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulseAxis = true }
        }
    }
}

struct GoalIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotateOuter = false
    @State private var rotateInner = false
    @State private var pulseWave = false
    var body: some View {
        ZStack {
            Circle().stroke(Color.mint.opacity(0.15), lineWidth: 1.5).frame(width: 110, height: 110)
                .scaleEffect(pulseWave ? 1.25 : 0.8).opacity(pulseWave ? 0 : 0.8)
            Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [6, 12]))
                .foregroundStyle(.mint.opacity(0.35)).frame(width: 96, height: 96).rotationEffect(.degrees(rotateOuter ? -360 : 0))
            Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [4, 8]))
                .foregroundStyle(.teal.opacity(0.25)).frame(width: 80, height: 80).rotationEffect(.degrees(rotateInner ? 360 : 0))
            ForEach(0..<4) { i in
                Rectangle().fill(Color.mint.opacity(0.2)).frame(width: 1.5, height: 8).offset(y: -44).rotationEffect(.degrees(Double(i) * 90))
            }
            Image(systemName: "target").font(.system(size: 40))
                .foregroundStyle(LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: .mint.opacity(0.45), radius: 10)
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 16).repeatForever(autoreverses: false)) { rotateOuter = true }
            withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) { rotateInner = true }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) { pulseWave = true }
        }
    }
}

struct FocusIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale = false
    @State private var rotate = false
    var body: some View {
        ZStack {
            Image(systemName: "heart.fill").font(.system(size: 40)).foregroundStyle(Color.red.opacity(0.15))
                .scaleEffect(scale ? 1.35 : 0.8).opacity(scale ? 0 : 1)
            Circle()
                .stroke(
                    LinearGradient(colors: [.red.opacity(0.3), .clear, .pink.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
                .frame(width: 80, height: 80).rotationEffect(.degrees(rotate ? 360 : 0))
            Image(systemName: "heart.fill").font(.system(size: 46))
                .foregroundStyle(LinearGradient(colors: [.pink, .red], startPoint: .top, endPoint: .bottom))
                .scaleEffect(scale ? 1.08 : 0.94).shadow(color: .red.opacity(0.4), radius: 12)
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { scale = true }
            withAnimation(.linear(duration: 12).repeatForever(autoreverses: false)) { rotate = true }
        }
    }
}

struct CadenceIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var float = false
    @State private var shadowScale = false
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.mint.opacity(0.25), .clear], center: .center, startRadius: 0, endRadius: 40))
                .frame(width: 80, height: 80).scaleEffect(shadowScale ? 1.15 : 0.85)
            Image(systemName: "calendar").font(.system(size: 44))
                .foregroundStyle(LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                .offset(y: float ? -5 : 5).shadow(color: .mint.opacity(0.4), radius: 8)
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { float = true }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { shadowScale = true }
        }
    }
}

struct TimeIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var orbitalRotation: Double = 0
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 0.1, green: 0.1, blue: 0.25), Color(red: 0.05, green: 0.05, blue: 0.12)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 55
                    )
                )
                .frame(width: 100, height: 100)
                .overlay(
                    Circle().stroke(
                        LinearGradient(colors: [.white.opacity(0.12), .white.opacity(0.02)], startPoint: .top, endPoint: .bottom),
                        lineWidth: 1.5
                    )
                )
                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
            Circle()
                .stroke(
                    LinearGradient(colors: [.yellow.opacity(0.25), .purple.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
                .frame(width: 72, height: 72)
            ZStack {
                Image(systemName: "sun.max.fill").font(.system(size: 20))
                    .foregroundStyle(LinearGradient(colors: [.orange, .yellow], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .orange.opacity(0.55), radius: 6).offset(y: -36)
                Image(systemName: "moon.stars.fill").font(.system(size: 16))
                    .foregroundStyle(LinearGradient(colors: [.purple, .indigo], startPoint: .top, endPoint: .bottom))
                    .shadow(color: .purple.opacity(0.5), radius: 6).offset(y: 36)
            }.rotationEffect(.degrees(orbitalRotation))
            ForEach(0..<24) { i in
                Rectangle().fill(Color.white.opacity(i % 6 == 0 ? 0.25 : 0.08))
                    .frame(width: 1, height: i % 6 == 0 ? 5 : 2.5).offset(y: -48).rotationEffect(.degrees(Double(i) * 15))
            }
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) { orbitalRotation = 360 }
        }
    }
}

struct LengthIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gearRotation: Double = 0
    @State private var sandPulse = false
    @State private var tiltAngle: Double = -10
    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.35)).frame(width: 96, height: 96)
                .overlay(Circle().stroke(Color.white.opacity(0.06), lineWidth: 1.2))
            ZStack {
                Circle().stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 9]))
                    .foregroundStyle(.mint.opacity(0.18)).frame(width: 76, height: 76)
                ForEach(0..<8) { i in
                    Rectangle().fill(Color.mint.opacity(0.12)).frame(width: 6, height: 6).offset(y: -38).rotationEffect(.degrees(Double(i) * 45))
                }
            }.rotationEffect(.degrees(gearRotation))
            ZStack {
                Image(systemName: "hourglass").font(.system(size: 42))
                    .foregroundStyle(LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .mint.opacity(0.35), radius: 8)
                Rectangle().fill(Color.mint.opacity(0.6)).frame(width: 2, height: 18)
                    .opacity(sandPulse ? 0.3 : 0.9).shadow(color: .mint.opacity(0.5), radius: 2).offset(y: 1)
            }.rotationEffect(.degrees(tiltAngle))
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 25).repeatForever(autoreverses: false)) { gearRotation = 360 }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { sandPulse = true }
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { tiltAngle = 10 }
        }
    }
}

struct ProfileIndicatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let avatarIndex: Int
    @State private var pulseOuter = false
    var body: some View {
        ZStack {
            Circle()
                .stroke(LinearGradient(colors: [.white.opacity(0.15), .mint.opacity(0.2)], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                .frame(width: 104, height: 104).scaleEffect(pulseOuter ? 1.08 : 0.96).opacity(pulseOuter ? 0.3 : 0.7)
            let preset = avatarPresets[safe: avatarIndex] ?? avatarPresets[0]
            Circle().fill(LinearGradient(colors: preset.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 88, height: 88).shadow(color: preset.gradient.first?.opacity(0.4) ?? .clear, radius: 12)
            Image(systemName: preset.iconName).font(.system(size: 32, weight: .bold))
                .foregroundStyle(.white).shadow(color: .black.opacity(0.2), radius: 4)
        }.onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulseOuter = true }
        }
    }
}

struct GeneratingIndicatorView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let progress: Double
    @State private var rotateCog = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [palette.border, palette.primaryAccent.opacity(0.25)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
                .frame(width: 104, height: 104)
            Circle()
                .strokeBorder(style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [8, 16]))
                .foregroundStyle(palette.primaryAccent)
                .frame(width: 90, height: 90)
                .rotationEffect(.degrees(rotateCog && !reduceMotion ? 360 : 0))
            Text(String(format: "%.0f%%", progress * 100))
                .font(SanctuaryFont.roundedMetric(20))
                .foregroundStyle(palette.textPrimary)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                rotateCog = true
            }
        }
    }
}

// MARK: - Reusable bits

struct StepScaffold<Content: View>: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    var headerIcon: AnyView?
    @ViewBuilder let content: Content

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        VStack(spacing: 18) {
            if let headerIcon {
                headerIcon
                    .padding(.bottom, 6)
            }
            Text(title)
                .font(SanctuaryFont.serifTitle(24))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
            if let subtitle {
                Text(subtitle)
                    .font(SanctuaryFont.roundedBody(13))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
            }
            content
        }
    }
}

struct SelectRow: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    var icon: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeForeground: Color = palette.isDark ? .black : .white

        Button(action: action) {
            HStack(spacing: 16) {
                if let icon {
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundStyle(selected ? activeForeground : palette.primaryAccent)
                        .scaleEffect(selected ? 1.12 : 1.0)
                        .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.5), value: selected)
                }
                Text(title)
                    .font(SanctuaryFont.roundedTitle(15))
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(activeForeground)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
            .background(
                selected ? AnyShapeStyle(palette.primaryAccent) : AnyShapeStyle(palette.elevatedSurface.opacity(0.78)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? Color.clear : palette.border, lineWidth: 1)
            )
            .shadow(color: selected ? palette.primaryAccent.opacity(0.28) : .clear, radius: 8, y: 4)
            .foregroundStyle(selected ? activeForeground : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}

struct SelectChip: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let icon: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let activeForeground: Color = palette.isDark ? .black : .white

        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.bold())
                    .foregroundStyle(selected ? activeForeground : palette.primaryAccent)
                Text(title)
                    .font(SanctuaryFont.roundedCaption(12))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .background(
                selected ? AnyShapeStyle(palette.primaryAccent) : AnyShapeStyle(palette.elevatedSurface.opacity(0.78)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? Color.clear : palette.border, lineWidth: 1)
            )
            .shadow(color: selected ? palette.primaryAccent.opacity(0.28) : .clear, radius: 8, y: 4)
            .foregroundStyle(selected ? activeForeground : palette.textPrimary)
        }
        .buttonStyle(.tactile)
    }
}
