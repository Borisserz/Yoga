import Foundation
internal import SwiftUI

enum SanctuaryArtworkShape: Equatable, Sendable {
    case rounded(CGFloat)
    case circle
}

private nonisolated struct SanctuaryPortalShape: InsettableShape {
    let shape: SanctuaryArtworkShape
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let insetRect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        switch shape {
        case .circle:
            return Circle().path(in: insetRect)
        case .rounded(let radius):
            return RoundedRectangle(
                cornerRadius: max(0, radius - insetAmount),
                style: .continuous
            ).path(in: insetRect)
        }
    }

    func inset(by amount: CGFloat) -> SanctuaryPortalShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

/// Clean inset-outlined artwork container with zero heavy shadows or specular gradient strokes.
struct SanctuaryArtworkPortal: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme

    let assetName: String
    let size: CGFloat
    let shape: SanctuaryArtworkShape
    let saturation: Double
    let opacity: Double
    let borderWidth: CGFloat
    let shadowRadius: CGFloat
    let paletteOverride: SanctuaryPalette?

    init(
        assetName: String,
        size: CGFloat,
        shape: SanctuaryArtworkShape = .rounded(SanctuaryRadius.inset),
        saturation: Double = 1.0,
        opacity: Double = 1.0,
        borderWidth: CGFloat = 0.75,
        shadowRadius: CGFloat = 0,
        paletteOverride: SanctuaryPalette? = nil
    ) {
        self.assetName = assetName
        self.size = size
        self.shape = shape
        self.saturation = saturation
        self.opacity = opacity
        self.borderWidth = borderWidth
        self.shadowRadius = shadowRadius
        self.paletteOverride = paletteOverride
    }

    var body: some View {
        let palette = paletteOverride ?? themeManager.palette(for: colorScheme)
        let portal = SanctuaryPortalShape(shape: shape)

        Image(decorative: assetName)
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .saturation(saturation)
            .opacity(opacity)
            .background {
                if opacity < 1 {
                    palette.elevatedSurface
                }
            }
            .clipShape(portal)
            .overlay {
                if borderWidth > 0 {
                    portal.strokeBorder(
                        palette.isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08),
                        lineWidth: min(borderWidth, 1.0)
                    )
                }
            }
    }
}
