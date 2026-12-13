import Foundation
internal import SwiftUI

struct SanctuaryGlassModifier: ViewModifier {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let cornerRadius: CGFloat
    let tint: Color?
    let paletteOverride: SanctuaryPalette?

    func body(content: Content) -> some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let appliedTint = tint ?? palette.glassTint

        if #available(iOS 26, *) {
            content
                .background(palette.surface.opacity(palette.isDark ? 0.52 : 0.72), in: shape)
                .glassEffect(.regular.tint(appliedTint), in: shape)
                .overlay(shape.strokeBorder(palette.border, lineWidth: 1))
        } else {
            content
                .background(palette.surface.opacity(palette.isDark ? 0.55 : 0.82), in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(palette.isDark ? 0.22 : 0.7),
                                palette.border
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
                )
        }
    }
}

extension View {
    func sanctuaryGlass(
        cornerRadius: CGFloat = 24,
        tint: Color? = nil,
        paletteOverride: SanctuaryPalette? = nil
    ) -> some View {
        modifier(SanctuaryGlassModifier(cornerRadius: cornerRadius, tint: tint, paletteOverride: paletteOverride))
    }
}

struct SanctuaryBackdropView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animate: Bool
    let paletteOverride: SanctuaryPalette?

    @State private var startDate = Date()

    init(animate: Bool, paletteOverride: SanctuaryPalette? = nil) {
        self.animate = animate
        self.paletteOverride = paletteOverride
    }

    var body: some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let moving = animate && !reduceMotion

        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !moving)) { timeline in
            let elapsed = moving ? Float(timeline.date.timeIntervalSince(startDate)) : 0
            ZStack {
                palette.background.ignoresSafeArea()

                Circle()
                    .fill(palette.glowA)
                    .frame(width: 340, height: 340)
                    .blur(radius: 105)
                    .offset(x: moving ? 90 : -90, y: moving ? -180 : -60)

                Circle()
                    .fill(palette.glowB)
                    .frame(width: 300, height: 300)
                    .blur(radius: 100)
                    .offset(x: moving ? -100 : 100, y: moving ? 190 : 40)

                Circle()
                    .fill(palette.glowC)
                    .frame(width: 260, height: 260)
                    .blur(radius: 90)
                    .offset(x: moving ? 40 : -40, y: moving ? 30 : 180)
            }
            .visualEffect { content, proxy in
                content.colorEffect(
                    ShaderLibrary.sanctuaryAurora(
                        .float2(proxy.size),
                        .float(elapsed),
                        .color(palette.primaryAccent),
                        .color(palette.secondaryAccent)
                    )
                )
            }
        }
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeInOut(duration: 9).repeatForever(autoreverses: true), value: animate)
    }
}
