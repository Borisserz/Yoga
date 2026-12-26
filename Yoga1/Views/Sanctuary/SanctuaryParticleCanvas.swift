import Foundation
internal import SwiftUI

/// Renders 18 deterministic floating ambient particles over the Sanctuary diorama
/// (warm blossom petals in Day mode, luminous firefly sparks in Night mode).
struct SanctuaryParticleCanvas: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let isDarkOverride: Bool?

    @State private var startDate = Date()

    private struct ParticleSeed {
        let baseX: Double
        let baseY: Double
        let radius: Double
        let speed: Double
        let phase: Double
        let drift: Double
        let warmTone: Bool
    }

    private static let seeds: [ParticleSeed] = (0..<18).map { index in
        let idx = Double(index)
        let fracX = ((idx * 0.61803398875) + 0.13).truncatingRemainder(dividingBy: 1.0)
        let fracY = ((idx * 0.38196601125) + 0.07).truncatingRemainder(dividingBy: 1.0)
        return ParticleSeed(
            baseX: 0.06 + fracX * 0.88,
            baseY: 0.08 + fracY * 0.84,
            radius: 2.6 + Double(index % 4) * 1.1,
            speed: 0.045 + Double(index % 5) * 0.012,
            phase: idx * 1.37,
            drift: 10.0 + Double(index % 3) * 6.0,
            warmTone: index.isMultiple(of: 2)
        )
    }

    init(isDarkOverride: Bool? = nil) {
        self.isDarkOverride = isDarkOverride
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let isDark = isDarkOverride ?? palette.isDark
        let isAnimating = !reduceMotion && scenePhase == .active

        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let elapsed = isAnimating ? timeline.date.timeIntervalSince(startDate) : 0.0
            Canvas { context, size in
                guard size.width > 0, size.height > 0 else { return }
                for seed in Self.seeds {
                    drawParticle(seed, in: &context, size: size, elapsed: elapsed, isDark: isDark)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawParticle(
        _ seed: ParticleSeed,
        in context: inout GraphicsContext,
        size: CGSize,
        elapsed: Double,
        isDark: Bool
    ) {
        let rawY = isDark
            ? (seed.baseY - elapsed * seed.speed * 0.45).truncatingRemainder(dividingBy: 1.0)
            : (seed.baseY + elapsed * seed.speed).truncatingRemainder(dividingBy: 1.0)
        let wrappedY = rawY < 0 ? rawY + 1.0 : rawY
        let sway = sin(elapsed * 0.95 + seed.phase) * seed.drift
        let x = seed.baseX * size.width + sway
        let y = wrappedY * size.height

        if isDark {
            let pulse = reduceMotion ? 0.8 : (0.55 + 0.45 * sin(elapsed * 2.1 + seed.phase))
            let sparkColor = seed.warmTone
                ? SanctuaryPalette.night.secondaryAccent
                : SanctuaryPalette.night.primaryAccent
            let haloRadius = seed.radius * 2.6
            let haloRect = CGRect(x: x - haloRadius, y: y - haloRadius, width: haloRadius * 2, height: haloRadius * 2)
            context.fill(Path(ellipseIn: haloRect), with: .color(sparkColor.opacity(0.22 * pulse)))

            let coreRadius = seed.radius * 0.72
            let coreRect = CGRect(x: x - coreRadius, y: y - coreRadius, width: coreRadius * 2, height: coreRadius * 2)
            context.fill(Path(ellipseIn: coreRect), with: .color(sparkColor.opacity(0.88 * pulse)))
        } else {
            let petalColor = seed.warmTone
                ? SanctuaryPalette.day.breathTeal.opacity(0.45)
                : SanctuaryPalette.day.primaryAccent.opacity(0.38)
            let angle = Angle.radians(elapsed * 0.8 + seed.phase)
            var localContext = context
            localContext.translateBy(x: x, y: y)
            localContext.rotate(by: angle)
            let petalRect = CGRect(
                x: -seed.radius * 1.1,
                y: -seed.radius * 0.62,
                width: seed.radius * 2.2,
                height: seed.radius * 1.24
            )
            localContext.fill(Path(ellipseIn: petalRect), with: .color(petalColor))
        }
    }
}
