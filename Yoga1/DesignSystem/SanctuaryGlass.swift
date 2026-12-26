import Foundation
internal import SwiftUI

/// Pure matte native Apple surface for grouped cards (zero drop shadows, zero gradient rim strokes).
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
        let fillSurface = elevated && palette.isDark ? palette.elevatedSurface : palette.surface

        content
            .background(fillSurface, in: shape)
    }
}

/// Native floating HUD chrome strictly for transient overlays over camera/video and floating bars.
struct SanctuaryGlassModifier: ViewModifier {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool
    let paletteOverride: SanctuaryPalette?

    func body(content: Content) -> some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        if reduceTransparency {
            content
                .background(palette.surface, in: shape)
                .overlay {
                    shape.strokeBorder(palette.border, lineWidth: 0.5)
                }
        } else if #available(iOS 26, *) {
            content
                .glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: shape
                )
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(palette.border, lineWidth: 0.5)
                }
        }
    }
}

struct SanctuaryGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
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

    /// Pass-through retained for compatibility; vertical feed cards stay spatially stable on scroll.
    func sanctuaryScrollCard() -> some View {
        self
    }

    func sanctuarySymbolBounce<V: Equatable>(value: V) -> some View {
        modifier(SanctuarySymbolBounceModifier(value: value))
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

/// Calm, flat Apple semantic grouped canvas replacing the 24fps Metal aurora shader.
struct SanctuaryBackdropView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let animate: Bool
    let paletteOverride: SanctuaryPalette?

    init(animate: Bool = false, paletteOverride: SanctuaryPalette? = nil) {
        self.animate = animate
        self.paletteOverride = paletteOverride
    }

    var body: some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        palette.background
            .ignoresSafeArea()
    }
}
