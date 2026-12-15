import Foundation
internal import SwiftUI

enum SanctuaryArtworkShape: Equatable, Sendable {
    case rounded(CGFloat)
    case circle
}

/// Unified glass-bordered portal for opaque 3D studio renders, preventing hard square edges across Day & Night modes.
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
        shape: SanctuaryArtworkShape = .rounded(20),
        saturation: Double = 1.0,
        opacity: Double = 1.0,
        borderWidth: CGFloat = 1.2,
        shadowRadius: CGFloat = 10,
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
            .clipShape(portalShape)
            .overlay {
                if borderWidth > 0 {
                    borderStroke(palette: palette)
                }
            }
            .shadow(
                color: Color.black.opacity(palette.isDark ? 0.36 : 0.16),
                radius: shadowRadius,
                y: shadowRadius * 0.4
            )
    }

    private var portalShape: AnyShape {
        switch shape {
        case .circle:
            return AnyShape(Circle())
        case .rounded(let radius):
            return AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }

    @ViewBuilder
    private func borderStroke(palette: SanctuaryPalette) -> some View {
        let strokeGradient = LinearGradient(
            colors: [
                Color.white.opacity(palette.isDark ? 0.45 : 0.72),
                palette.border
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        switch shape {
        case .circle:
            Circle()
                .strokeBorder(strokeGradient, lineWidth: borderWidth)
        case .rounded(let radius):
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(strokeGradient, lineWidth: borderWidth)
        }
    }
}
