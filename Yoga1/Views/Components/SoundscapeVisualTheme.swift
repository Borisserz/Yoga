internal import SwiftUI

enum SoundscapeAtmosphereKind: Sendable {
    case rain
    case forest
    case bowls
    case ocean
    case dawn
    case cosmos
}

/// Visual artwork, lighting palette, and atmosphere recipe mapped 1-to-1 to `YogaSoundscape`.
struct SoundscapeVisualTheme: Sendable {
    let artworkName: String
    let taglineKey: String
    let accent: Color
    let secondary: Color
    let scrimTop: Color
    let scrimBottom: Color
    let atmosphere: SoundscapeAtmosphereKind

    static func theme(for soundscape: YogaSoundscape) -> SoundscapeVisualTheme {
        switch soundscape {
        case .templeRain:
            return SoundscapeVisualTheme(
                artworkName: "scene_temple_rain",
                taglineKey: "ambient.tagline.temple_rain",
                accent: Color(hex: 0x4CE0C2),
                secondary: Color(hex: 0x5B8FB9),
                scrimTop: Color(hex: 0x09161D),
                scrimBottom: Color(hex: 0x061015),
                atmosphere: .rain
            )
        case .cedarForest:
            return SoundscapeVisualTheme(
                artworkName: "scene_cedar_forest",
                taglineKey: "ambient.tagline.cedar_forest",
                accent: Color(hex: 0x7BD389),
                secondary: Color(hex: 0xE2C174),
                scrimTop: Color(hex: 0x0A1710),
                scrimBottom: Color(hex: 0x06100B),
                atmosphere: .forest
            )
        case .tibetanBowls:
            return SoundscapeVisualTheme(
                artworkName: "scene_tibetan_bowls",
                taglineKey: "ambient.tagline.tibetan_bowls",
                accent: Color(hex: 0xF4C97A),
                secondary: Color(hex: 0xDF8B57),
                scrimTop: Color(hex: 0x1A1109),
                scrimBottom: Color(hex: 0x110B06),
                atmosphere: .bowls
            )
        case .oceanDusk:
            return SoundscapeVisualTheme(
                artworkName: "scene_ocean_dusk",
                taglineKey: "ambient.tagline.ocean_dusk",
                accent: Color(hex: 0x63CCF0),
                secondary: Color(hex: 0x8D7DF0),
                scrimTop: Color(hex: 0x091224),
                scrimBottom: Color(hex: 0x050B16),
                atmosphere: .ocean
            )
        case .morningBirds:
            return SoundscapeVisualTheme(
                artworkName: "scene_morning_birds",
                taglineKey: "ambient.tagline.morning_birds",
                accent: Color(hex: 0xF6B86B),
                secondary: Color(hex: 0x7AC8A4),
                scrimTop: Color(hex: 0x1B140C),
                scrimBottom: Color(hex: 0x120D08),
                atmosphere: .dawn
            )
        case .nightCosmos:
            return SoundscapeVisualTheme(
                artworkName: "scene_night_cosmos",
                taglineKey: "ambient.tagline.night_cosmos",
                accent: Color(hex: 0xA494FF),
                secondary: Color(hex: 0x4CE0C2),
                scrimTop: Color(hex: 0x09081B),
                scrimBottom: Color(hex: 0x050411),
                atmosphere: .cosmos
            )
        }
    }
}

/// Real-time procedural atmosphere overlay tailored to each soundscape location.
struct SoundscapeAtmosphereCanvas: View {
    let theme: SoundscapeVisualTheme
    let expansion: Double
    let elapsed: Double

    var body: some View {
        Canvas { context, size in
            switch theme.atmosphere {
            case .rain:
                drawRain(context: &context, size: size)
            case .forest:
                drawForest(context: &context, size: size)
            case .bowls:
                drawBowls(context: &context, size: size)
            case .ocean:
                drawOcean(context: &context, size: size)
            case .dawn:
                drawDawn(context: &context, size: size)
            case .cosmos:
                drawCosmos(context: &context, size: size)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawRain(context: inout GraphicsContext, size: CGSize) {
        for idx in 0..<26 {
            let seed = Double(idx)
            let xBase = ((seed * 67.3).truncatingRemainder(dividingBy: 100.0) / 100.0) * size.width
            let speed = 135.0 + Double(idx % 5) * 32.0
            let yPos = ((elapsed * speed + seed * 89.0).truncatingRemainder(dividingBy: size.height + 80.0)) - 40.0
            let length = 16.0 + Double(idx % 4) * 7.0
            var drop = Path()
            drop.move(to: CGPoint(x: xBase, y: yPos))
            drop.addLine(to: CGPoint(x: xBase - 4.0, y: yPos + length))
            let alpha = 0.14 + Double(idx % 3) * 0.06
            context.stroke(drop, with: .color(theme.accent.opacity(alpha)), lineWidth: 1.1)
        }
        for rippleIdx in 0..<4 {
            let phase = (elapsed * 0.35 + Double(rippleIdx) * 0.25).truncatingRemainder(dividingBy: 1.0)
            let cx = size.width * (0.2 + Double(rippleIdx) * 0.2)
            let cy = size.height * (0.72 + Double(rippleIdx % 2) * 0.1)
            let rx = 14.0 + phase * 44.0
            let ry = rx * 0.32
            let rect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(theme.accent.opacity((1.0 - phase) * 0.22)),
                lineWidth: 1.2
            )
        }
    }

    private func drawForest(context: inout GraphicsContext, size: CGSize) {
        for ray in 0..<3 {
            let xTop = size.width * (0.18 + Double(ray) * 0.28)
            var beam = Path()
            beam.move(to: CGPoint(x: xTop, y: -20))
            beam.addLine(to: CGPoint(x: xTop + 42, y: -20))
            beam.addLine(to: CGPoint(x: xTop + 130, y: size.height * 0.72))
            beam.addLine(to: CGPoint(x: xTop + 30, y: size.height * 0.72))
            beam.closeSubpath()
            let sway = 0.055 + 0.025 * sin(elapsed * 0.4 + Double(ray))
            context.fill(beam, with: .color(theme.secondary.opacity(sway)))
        }
        for idx in 0..<18 {
            let seed = Double(idx)
            let x = size.width * (0.08 + 0.84 * (0.5 + 0.5 * sin(seed * 1.9 + elapsed * 0.15)))
            let y = size.height * (0.15 + 0.70 * (0.5 + 0.5 * cos(seed * 1.3 + elapsed * 0.11)))
            let r = 2.0 + Double(idx % 3) * 1.4
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            let color = idx.isMultiple(of: 2) ? theme.secondary : theme.accent
            context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.24)))
        }
    }

    private func drawBowls(context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
        let maxR = min(size.width, size.height) * 0.46
        for idx in 0..<5 {
            let wave = (elapsed * 0.22 + Double(idx) * 0.2).truncatingRemainder(dividingBy: 1.0)
            let radius = 64.0 + wave * maxR + expansion * 10.0
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            let color = idx.isMultiple(of: 2) ? theme.accent : theme.secondary
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(color.opacity((1.0 - wave) * 0.28)),
                lineWidth: 1.4
            )
        }
    }

    private func drawOcean(context: inout GraphicsContext, size: CGSize) {
        for layer in 0..<3 {
            let baseY = size.height * (0.72 + Double(layer) * 0.065)
            let amp = 8.0 + Double(layer) * 4.0 + expansion * 3.0
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: size.height))
            for step in stride(from: 0.0, through: Double(size.width), by: 14.0) {
                let phase = step * 0.014 + elapsed * (0.7 + Double(layer) * 0.25) + Double(layer)
                wave.addLine(to: CGPoint(x: step, y: baseY + sin(phase) * amp))
            }
            wave.addLine(to: CGPoint(x: size.width, y: size.height))
            wave.closeSubpath()
            let fill = layer == 0 ? theme.secondary.opacity(0.14) : theme.accent.opacity(0.11 + Double(layer) * 0.03)
            context.fill(wave, with: .color(fill))
        }
        for idx in 0..<14 {
            let seed = Double(idx)
            let x = size.width * ((seed * 41.7).truncatingRemainder(dividingBy: 100.0) / 100.0)
            let y = size.height * (0.68 + Double(idx % 5) * 0.055)
            let alpha = 0.14 + 0.18 * (0.5 + 0.5 * sin(elapsed * 1.8 + seed))
            let rect = CGRect(x: x - 4, y: y - 1, width: 8, height: 2)
            context.fill(Path(ellipseIn: rect), with: .color(theme.accent.opacity(alpha)))
        }
    }

    private func drawDawn(context: inout GraphicsContext, size: CGSize) {
        let origin = CGPoint(x: size.width * 0.5, y: size.height * 0.16)
        for ray in 0..<5 {
            let angle = -0.55 + Double(ray) * 0.275 + sin(elapsed * 0.25 + Double(ray)) * 0.04
            var path = Path()
            path.move(to: origin)
            path.addLine(to: CGPoint(x: origin.x + sin(angle - 0.08) * size.height * 0.75, y: size.height * 0.8))
            path.addLine(to: CGPoint(x: origin.x + sin(angle + 0.08) * size.height * 0.75, y: size.height * 0.8))
            path.closeSubpath()
            context.fill(path, with: .color(theme.accent.opacity(0.055)))
        }
        for idx in 0..<18 {
            let seed = Double(idx)
            let x = size.width * (0.12 + 0.76 * ((seed * 37.1).truncatingRemainder(dividingBy: 100.0) / 100.0))
            let y = size.height * (0.92 - ((elapsed * 0.03 + seed * 0.11).truncatingRemainder(dividingBy: 0.75)))
            let r = 1.6 + Double(idx % 3) * 0.9
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(theme.secondary.opacity(0.24)))
        }
    }

    private func drawCosmos(context: inout GraphicsContext, size: CGSize) {
        for idx in 0..<28 {
            let seed = Double(idx)
            let x = size.width * ((seed * 53.7).truncatingRemainder(dividingBy: 100.0) / 100.0)
            let y = size.height * 0.78 * ((seed * 31.3).truncatingRemainder(dividingBy: 100.0) / 100.0)
            let r = 1.0 + Double(idx % 3) * 0.7
            let twinkle = 0.18 + 0.45 * (0.5 + 0.5 * sin(elapsed * 1.9 + seed * 1.7))
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(twinkle)))
        }
        for idx in 0..<10 {
            let seed = Double(idx)
            let x = size.width * (0.1 + 0.8 * (0.5 + 0.5 * cos(elapsed * 0.14 + seed * 1.4)))
            let y = size.height * (0.2 + 0.6 * (0.5 + 0.5 * sin(elapsed * 0.11 + seed * 1.8)))
            let r = 2.4 + Double(idx % 2) * 1.2
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            let glow = idx.isMultiple(of: 2) ? theme.secondary : theme.accent
            context.fill(Path(ellipseIn: rect), with: .color(glow.opacity(0.32)))
        }
    }
}

/// Visual thumbnail card used in Space of Flow's horizontal location picker strip.
struct SoundscapeLocationCard: View {
    let soundscape: YogaSoundscape
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let theme = SoundscapeVisualTheme.theme(for: soundscape)

        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Image(decorative: theme.artworkName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 140, height: 88)
                    .clipped()

                LinearGradient(
                    colors: [
                        theme.scrimTop.opacity(0.18),
                        theme.scrimBottom.opacity(0.84)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Image(systemName: soundscape.symbolName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(isSelected ? .black : .white)
                            .frame(width: 26, height: 26)
                            .background(
                                isSelected ? theme.accent : Color.black.opacity(0.38),
                                in: Circle()
                            )

                        Spacer()

                        if isSelected {
                            Image(systemName: "waveform")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(theme.accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.45), in: Capsule())
                        }
                    }

                    Spacer()

                    Text(L(soundscape.titleKey))
                        .font(SanctuaryFont.roundedTitle(12))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .padding(10)
            }
            .frame(width: 140, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? theme.accent : Color.white.opacity(0.24), lineWidth: isSelected ? 2.2 : 1.0)
            )
            .shadow(color: isSelected ? theme.accent.opacity(0.42) : .black.opacity(0.25), radius: isSelected ? 10 : 4, y: 3)
            .scaleEffect(isSelected ? 1.03 : 1.0)
        }
        .buttonStyle(.tactile)
    }
}
