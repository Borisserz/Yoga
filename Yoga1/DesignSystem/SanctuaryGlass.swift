import Foundation
internal import SwiftUI

/// Calm matte surface for scrolling content cards ("ceramic & obsidian"),
/// separating reading surfaces from floating Liquid Glass chrome.
struct SanctuaryCardModifier: ViewModifier {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let cornerRadius: CGFloat
    let elevated: Bool
    let tint: Color?
    let paletteOverride: SanctuaryPalette?

    func body(content: Content) -> some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let baseSurface = elevated ? palette.elevatedSurface : palette.surface

        content
            .background {
                ZStack {
                    shape.fill(baseSurface.opacity(palette.isDark ? 0.92 : 0.96))
                    if let tint {
                        shape.fill(tint.opacity(palette.isDark ? 0.14 : 0.08))
                    }
                }
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(palette.isDark ? 0.12 : 0.78),
                            palette.border
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
            )
            .shadow(
                color: Color.black.opacity(palette.isDark ? 0.24 : 0.05),
                radius: elevated ? 14 : 8,
                y: elevated ? 5 : 3
            )
    }
}

/// Liquid Glass chrome for floating controls, pills, HUDs, and toolbars.
struct SanctuaryGlassModifier: ViewModifier {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool
    let paletteOverride: SanctuaryPalette?

    func body(content: Content) -> some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let appliedTint = tint ?? palette.glassTint

        if #available(iOS 26, *) {
            content
                .glassEffect(
                    interactive ? .regular.tint(appliedTint).interactive() : .regular.tint(appliedTint),
                    in: shape
                )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(palette.surface.opacity(palette.isDark ? 0.42 : 0.62), in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(palette.isDark ? 0.22 : 0.72),
                                palette.border
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
                )
                .shadow(
                    color: Color.black.opacity(palette.isDark ? 0.22 : 0.06),
                    radius: 10,
                    y: 4
                )
        }
    }
}

struct SanctuaryGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 12, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    func sanctuaryCard(
        cornerRadius: CGFloat = SanctuaryRadius.card,
        elevated: Bool = false,
        tint: Color? = nil,
        paletteOverride: SanctuaryPalette? = nil
    ) -> some View {
        modifier(
            SanctuaryCardModifier(
                cornerRadius: cornerRadius,
                elevated: elevated,
                tint: tint,
                paletteOverride: paletteOverride
            )
        )
    }

    func sanctuaryGlass(
        cornerRadius: CGFloat = SanctuaryRadius.card,
        tint: Color? = nil,
        interactive: Bool = false,
        paletteOverride: SanctuaryPalette? = nil
    ) -> some View {
        modifier(
            SanctuaryGlassModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                interactive: interactive,
                paletteOverride: paletteOverride
            )
        )
    }

    func sanctuaryScrollCard() -> some View {
        modifier(SanctuaryScrollCardModifier())
    }

    func sanctuarySymbolBounce<V: Equatable>(value: V) -> some View {
        modifier(SanctuarySymbolBounceModifier(value: value))
    }
}

private struct SanctuaryScrollCardModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let disableScale = reduceMotion
        content.scrollTransition(.interactive, axis: .vertical) { view, phase in
            view
                .scaleEffect(disableScale ? 1.0 : (phase.isIdentity ? 1.0 : 0.97))
                .opacity(phase.isIdentity ? 1.0 : 0.88)
        }
    }
}

private struct SanctuarySymbolBounceModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: V

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.symbolEffect(.bounce, value: value)
        }
    }
}

struct SanctuaryBackdropView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let animate: Bool
    let paletteOverride: SanctuaryPalette?

    @State private var segmentStartDate = Date()
    @State private var accumulatedElapsed: Float = 0

    init(animate: Bool, paletteOverride: SanctuaryPalette? = nil) {
        self.animate = animate
        self.paletteOverride = paletteOverride
    }

    var body: some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let moving = animate && !reduceMotion && scenePhase == .active

        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !moving)) { timeline in
            let elapsed = moving
                ? accumulatedElapsed + max(0, Float(timeline.date.timeIntervalSince(segmentStartDate)))
                : accumulatedElapsed
            MeshGradient(
                width: 3,
                height: 3,
                points: Self.meshPoints(elapsed: elapsed),
                colors: Self.meshColors(isDark: palette.isDark),
                smoothsColors: true
            )
            .ignoresSafeArea()
            .visualEffect { content, proxy in
                content.colorEffect(
                    ShaderLibrary.sanctuaryAurora(
                        .float2(proxy.size),
                        .float(elapsed),
                        .color(palette.primaryAccent),
                        .color(palette.secondaryAccent),
                        .float(palette.isDark ? 0.14 : 0.05)
                    )
                )
            }
        }
        .ignoresSafeArea()
        .onChange(of: moving) { wasMoving, isMoving in
            if wasMoving && !isMoving {
                accumulatedElapsed += max(0, Float(Date().timeIntervalSince(segmentStartDate)))
            } else if !wasMoving && isMoving {
                segmentStartDate = Date()
            }
        }
    }

    private static func meshPoints(elapsed: Float) -> [SIMD2<Float>] {
        let dx = Float(sin(Double(elapsed) * 0.35)) * 0.09
        let dy = Float(cos(Double(elapsed) * 0.28)) * 0.08
        return [
            SIMD2(0.0, 0.0), SIMD2(0.5 + dx * 0.6, 0.0), SIMD2(1.0, 0.0),
            SIMD2(0.0, 0.5 + dy * 0.6), SIMD2(0.5 + dx, 0.5 + dy), SIMD2(1.0, 0.5 - dy * 0.6),
            SIMD2(0.0, 1.0), SIMD2(0.5 - dx * 0.6, 1.0), SIMD2(1.0, 1.0)
        ]
    }

    private static func meshColors(isDark: Bool) -> [Color] {
        if isDark {
            return [
                Color(hex: 0x0B0E0D), Color(hex: 0x0F1C19), Color(hex: 0x102320),
                Color(hex: 0x111A18), Color(hex: 0x1A2D28), Color(hex: 0x162425),
                Color(hex: 0x0E1211), Color(hex: 0x1D1A18), Color(hex: 0x241D1B)
            ]
        }
        return [
            Color(hex: 0xF8F4EC), Color(hex: 0xEFE3D2), Color(hex: 0xF6EFE5),
            Color(hex: 0xF2EAE0), Color(hex: 0xE5ECE6), Color(hex: 0xF5EDE2),
            Color(hex: 0xF7F1E8), Color(hex: 0xECE5DA), Color(hex: 0xE5ECE6)
        ]
    }
}
