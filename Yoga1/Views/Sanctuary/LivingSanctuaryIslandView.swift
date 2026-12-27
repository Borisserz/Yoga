import Foundation
internal import SwiftUI

/// Time-of-day atmospheric lighting preset for the Living 3D Sanctuary Island.
enum SanctuaryTimeAtmosphere: Sendable, Equatable {
    case morningDew
    case daylight
    case eveningLanterns

    static func current(isDark: Bool, date: Date = Date()) -> SanctuaryTimeAtmosphere {
        if isDark { return .eveningLanterns }
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 19 || hour < 6 { return .eveningLanterns }
        if hour < 11 { return .morningDew }
        return .daylight
    }

    var shaderMode: Float {
        switch self {
        case .daylight: return 0.0
        case .morningDew: return 1.0
        case .eveningLanterns: return 2.0
        }
    }

    var label: String {
        switch self {
        case .morningDew: return L("Morning Dew")
        case .daylight: return L("Daylight Calm")
        case .eveningLanterns: return L("Evening Lanterns")
        }
    }

    var icon: String {
        switch self {
        case .morningDew: return "sunrise.fill"
        case .daylight: return "sun.max.fill"
        case .eveningLanterns: return "moon.stars.fill"
        }
    }
}

// MARK: - Stage-Exact Waterfalls, Pond Ripples, Lanterns & XP Sprout Anchors

private struct WaterfallStreamSpec: Sendable {
    let top: CGPoint
    let bottom: CGPoint
    let width: CGFloat
    let ribbonCount: Int
    let speed: Double
    let isCurvedArc: Bool
}

private struct BotanicalBudAnchor: Sendable {
    let position: CGPoint
    let threshold: Double   // 0..1 stageProgress threshold when this leaf/bud opens
    let tintHex: UInt32
    let isLotus: Bool
}

private struct StageHydrologyProfile: Sendable {
    let waterfallShaderBox: (Float, Float, Float, Float) // (xMin, yMin, xMax, yMax)
    let streams: [WaterfallStreamSpec]
    let wateringTarget: CGPoint
    let lanternPoints: [CGPoint]
    let buds: [BotanicalBudAnchor]

    static func profile(for stage: SanctuaryStage) -> StageHydrologyProfile {
        switch stage {
        case .seedling:
            return StageHydrologyProfile(
                waterfallShaderBox: (0, 0, 0, 0),
                streams: [],
                wateringTarget: CGPoint(x: 0.50, y: 0.34),
                lanternPoints: [],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.43, y: 0.30), threshold: 0.12, tintHex: 0x34C698, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.57, y: 0.29), threshold: 0.34, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.36, y: 0.47), threshold: 0.58, tintHex: 0x22C55E, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.64, y: 0.48), threshold: 0.80, tintHex: 0xF9A8D4, isLotus: true)
                ]
            )
        case .stoneCourtyard:
            return StageHydrologyProfile(
                waterfallShaderBox: (0, 0, 0, 0),
                streams: [],
                wateringTarget: CGPoint(x: 0.31, y: 0.29),
                lanternPoints: [CGPoint(x: 0.525, y: 0.335)],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.23, y: 0.24), threshold: 0.12, tintHex: 0x34C698, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.34, y: 0.19), threshold: 0.36, tintHex: 0xF9A8D4, isLotus: true),
                    BotanicalBudAnchor(position: CGPoint(x: 0.41, y: 0.27), threshold: 0.62, tintHex: 0xFBCFE8, isLotus: true),
                    BotanicalBudAnchor(position: CGPoint(x: 0.18, y: 0.32), threshold: 0.82, tintHex: 0x4ADE80, isLotus: false)
                ]
            )
        case .bambooGrove:
            return StageHydrologyProfile(
                waterfallShaderBox: (0.25, 0.45, 0.34, 0.55),
                streams: [
                    WaterfallStreamSpec(
                        top: CGPoint(x: 0.278, y: 0.466),
                        bottom: CGPoint(x: 0.312, y: 0.522),
                        width: 0.016,
                        ribbonCount: 3,
                        speed: 2.3,
                        isCurvedArc: true
                    )
                ],
                wateringTarget: CGPoint(x: 0.34, y: 0.46),
                lanternPoints: [],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.20, y: 0.35), threshold: 0.14, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.48, y: 0.24), threshold: 0.40, tintHex: 0x34C698, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.78, y: 0.36), threshold: 0.66, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.58, y: 0.61), threshold: 0.84, tintHex: 0xF9A8D4, isLotus: true)
                ]
            )
        case .lotusPond:
            return StageHydrologyProfile(
                waterfallShaderBox: (0.26, 0.43, 0.69, 0.60),
                streams: [
                    WaterfallStreamSpec(
                        top: CGPoint(x: 0.302, y: 0.446),
                        bottom: CGPoint(x: 0.298, y: 0.522),
                        width: 0.024,
                        ribbonCount: 4,
                        speed: 2.1,
                        isCurvedArc: false
                    ),
                    WaterfallStreamSpec(
                        top: CGPoint(x: 0.648, y: 0.486),
                        bottom: CGPoint(x: 0.640, y: 0.582),
                        width: 0.036,
                        ribbonCount: 5,
                        speed: 2.4,
                        isCurvedArc: false
                    )
                ],
                wateringTarget: CGPoint(x: 0.52, y: 0.44),
                lanternPoints: [CGPoint(x: 0.535, y: 0.26), CGPoint(x: 0.665, y: 0.31)],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.35, y: 0.38), threshold: 0.12, tintHex: 0xF9A8D4, isLotus: true),
                    BotanicalBudAnchor(position: CGPoint(x: 0.27, y: 0.49), threshold: 0.38, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.63, y: 0.59), threshold: 0.62, tintHex: 0xF9A8D4, isLotus: true),
                    BotanicalBudAnchor(position: CGPoint(x: 0.74, y: 0.46), threshold: 0.82, tintHex: 0x34C698, isLotus: false)
                ]
            )
        case .mistPavilion:
            return StageHydrologyProfile(
                waterfallShaderBox: (0.61, 0.55, 0.74, 0.67),
                streams: [
                    WaterfallStreamSpec(
                        top: CGPoint(x: 0.672, y: 0.568),
                        bottom: CGPoint(x: 0.682, y: 0.652),
                        width: 0.078,
                        ribbonCount: 6,
                        speed: 1.95,
                        isCurvedArc: false
                    )
                ],
                wateringTarget: CGPoint(x: 0.74, y: 0.43),
                lanternPoints: [
                    CGPoint(x: 0.565, y: 0.402),
                    CGPoint(x: 0.215, y: 0.518),
                    CGPoint(x: 0.502, y: 0.608),
                    CGPoint(x: 0.794, y: 0.512)
                ],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.72, y: 0.38), threshold: 0.16, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.80, y: 0.43), threshold: 0.44, tintHex: 0x34C698, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.63, y: 0.55), threshold: 0.72, tintHex: 0xA7F3D0, isLotus: true)
                ]
            )
        case .eternalSanctuary:
            return StageHydrologyProfile(
                waterfallShaderBox: (0.68, 0.57, 0.79, 0.86),
                streams: [
                    WaterfallStreamSpec(
                        top: CGPoint(x: 0.732, y: 0.586),
                        bottom: CGPoint(x: 0.742, y: 0.832),
                        width: 0.068,
                        ribbonCount: 8,
                        speed: 2.75,
                        isCurvedArc: false
                    )
                ],
                wateringTarget: CGPoint(x: 0.60, y: 0.47),
                lanternPoints: [
                    CGPoint(x: 0.335, y: 0.642),
                    CGPoint(x: 0.452, y: 0.668)
                ],
                buds: [
                    BotanicalBudAnchor(position: CGPoint(x: 0.615, y: 0.490), threshold: 0.05, tintHex: 0x5EEAD4, isLotus: true),
                    BotanicalBudAnchor(position: CGPoint(x: 0.205, y: 0.375), threshold: 0.32, tintHex: 0x4ADE80, isLotus: false),
                    BotanicalBudAnchor(position: CGPoint(x: 0.815, y: 0.395), threshold: 0.60, tintHex: 0x34C698, isLotus: false)
                ]
            )
        }
    }
}

/// Reusable Living 3D Sanctuary Island engine combining:
/// - GPU Metal canopy wind sway, directional downward waterfall flow, touch ripples & growth shockwaves
/// - Live procedural flowing waterfalls, splashing droplets, foam mist, and expanding pond ripples
/// - Interactive watering shower (falling crystal droplets) on tap/nurture/completion
/// - XP-driven living leaves & lotus buds unfurling inside each stage (0...1 progress)
/// - Organic bottom-to-top root-to-canopy Metal growth reveal when evolving across stages
struct LivingSanctuaryIslandView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    let stage: SanctuaryStage
    let size: CGFloat
    let cornerRadius: CGFloat
    let palette: SanctuaryPalette
    var paletteOverride: SanctuaryPalette? = nil
    var interactive: Bool = true
    var enableGyro: Bool = true
    var showHintPill: Bool = false
    var isVisible: Bool = true
    /// Normalized 0...1 progress toward the next Sanctuary stage — drives visible sprouts, buds, and petals.
    var stageProgress: Double = 0.5
    /// Incrementing this counter triggers a watering droplet shower + golden-emerald growth surge.
    var growthTrigger: Int = 0
    var onTapNurture: (() -> Void)? = nil

    @State private var startDate = Date()
    @State private var rippleOrigin: CGPoint = .zero
    @State private var rippleTriggerDate: Date?
    @State private var growthTriggerDate: Date?
    @State private var wateringTriggerDate: Date?
    @State private var outgoingStage: SanctuaryStage?
    @State private var evolutionStartDate: Date?
    @State private var stageBloomScale: CGFloat = 1.0

    private var atmosphere: SanctuaryTimeAtmosphere {
        SanctuaryTimeAtmosphere.current(isDark: palette.isDark)
    }

    private var isAnimating: Bool {
        isVisible && !reduceMotion && scenePhase == .active
    }

    var body: some View {
        let portalShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let floatAmplitude: CGFloat = size >= 200 ? 4.5 : 2.6
        let breezeStrength: Float = size >= 200 ? 1.55 : 0.95
        let waterStrength: Float = size >= 200 ? 1.25 : 0.75
        let hydrology = StageHydrologyProfile.profile(for: stage)
        let clampedProgress = min(max(stageProgress, 0), 1)

        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let elapsed = isAnimating ? timeline.date.timeIntervalSince(startDate) : 0.0
            let floatWave = isAnimating ? sin(elapsed * 1.15) : 0.0
            let swayWave = isAnimating ? sin(elapsed * 0.68) : 0.0
            let offsetY = CGFloat(-floatWave) * floatAmplitude
            let shadowScale = 1.0 - CGFloat(floatWave) * 0.06
            let shadowOpacity = (palette.isDark ? 0.54 : 0.18) - Double(floatWave) * 0.03

            let touchElapsed: Float = rippleTriggerDate
                .map { Float(max(0.0, timeline.date.timeIntervalSince($0))) } ?? 10.0
            let touchStrength: Float = (touchElapsed < 1.8) ? (size >= 200 ? 5.2 : 3.0) : 0.0
            let growthElapsed: Float = growthTriggerDate
                .map { Float(max(0.0, timeline.date.timeIntervalSince($0))) } ?? 10.0
            let wateringElapsed: Double = wateringTriggerDate
                .map { max(0.0, timeline.date.timeIntervalSince($0)) } ?? 10.0

            let revealProgress: Float = {
                guard let evoDate = evolutionStartDate, !reduceMotion else { return 1.0 }
                let dt = timeline.date.timeIntervalSince(evoDate)
                let raw = min(max(dt / 1.15, 0.0), 1.0)
                // Smooth ease-out cubic growth curve
                let eased = 1.0 - pow(1.0 - raw, 3.0)
                return Float(eased)
            }()

            let origin = rippleOrigin
            let timeMode = atmosphere.shaderMode
            let wfBox = hydrology.waterfallShaderBox

            ZStack(alignment: .bottom) {
                // Grounded breathing floating shadow
                Ellipse()
                    .fill(Color.black.opacity(max(0.06, shadowOpacity)))
                    .frame(width: size * 0.72 * shadowScale, height: max(10, size * 0.072))
                    .blur(radius: size >= 200 ? 11 : 6)
                    .offset(y: size >= 200 ? 9 : 4)

                ZStack(alignment: .bottom) {
                    // Outgoing stage stays beneath while new stage grows upward from roots to canopy
                    if let outgoing = outgoingStage, revealProgress < 0.995 {
                        islandArtwork(for: outgoing)
                            .frame(width: size, height: size)
                            .opacity(Double(1.0 - max(0, (revealProgress - 0.65) / 0.35)))
                    }

                    islandArtwork(for: stage)
                        .frame(width: size, height: size)
                        .visualEffect { content, proxy in
                            content
                                .distortionEffect(
                                    ShaderLibrary.livingSanctuaryMotion(
                                        .float2(proxy.size),
                                        .float(Float(elapsed)),
                                        .float(breezeStrength),
                                        .float(waterStrength),
                                        .float2(origin),
                                        .float(touchElapsed),
                                        .float(touchStrength),
                                        .float(growthElapsed),
                                        .float4(wfBox.0, wfBox.1, wfBox.2, wfBox.3)
                                    ),
                                    maxSampleOffset: CGSize(width: 10, height: 10)
                                )
                                .colorEffect(
                                    ShaderLibrary.sanctuaryLivingLight(
                                        .float2(proxy.size),
                                        .float(Float(elapsed)),
                                        .float(timeMode),
                                        .float(growthElapsed)
                                    )
                                )
                                .colorEffect(
                                    ShaderLibrary.sanctuaryGrowthReveal(
                                        .float2(proxy.size),
                                        .float(Float(elapsed)),
                                        .float(revealProgress)
                                    )
                                )
                        }

                    // Live flowing waterfalls, pond ripples, XP-driven sprouting buds, watering shower & mist
                    if isAnimating {
                        SanctuaryWaterAndGrowthLayer(
                            profile: hydrology,
                            elapsed: elapsed,
                            stageProgress: clampedProgress,
                            growthElapsed: Double(growthElapsed),
                            wateringElapsed: wateringElapsed,
                            isEvening: atmosphere == .eveningLanterns,
                            isCompact: size < 160
                        )
                        .frame(width: size, height: size)
                        .allowsHitTesting(false)
                    }

                    if showHintPill {
                        Text("Tap to water & grow · Tilt to explore 3D")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.92))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.46), in: Capsule())
                            .padding(.bottom, 10)
                            .allowsHitTesting(false)
                    }
                }
                .frame(width: size, height: size)
                .clipShape(portalShape)
                .overlay(
                    portalShape.strokeBorder(
                        palette.isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08),
                        lineWidth: 0.75
                    )
                )
                .scaleEffect(stageBloomScale)
                .offset(y: offsetY)
                .rotation3DEffect(
                    .degrees(isAnimating ? swayWave * (size >= 200 ? 2.1 : 1.3) : 0),
                    axis: (x: 0.15, y: 1.0, z: 0.0),
                    perspective: 0.65
                )
                .modifier(ConditionalIslandGyroTilt(enabled: enableGyro && !reduceMotion, size: size, cornerRadius: cornerRadius))
                .modifier(ConditionalIslandTapGesture(enabled: interactive) { location in
                    guard !reduceMotion else {
                        onTapNurture?()
                        return
                    }
                    rippleOrigin = location
                    rippleTriggerDate = .now
                    growthTriggerDate = .now
                    wateringTriggerDate = .now
                    HapticsManager.shared.playSelection()
                    onTapNurture?()
                })
            }
        }
        .frame(width: size, height: size + (size >= 200 ? 16 : 8))
        .onChange(of: stage) { oldStage, newStage in
            guard oldStage != newStage else { return }
            if !reduceMotion {
                outgoingStage = oldStage
                evolutionStartDate = .now
            }
            fireGrowthBloom(celebrate: true)
        }
        .onChange(of: growthTrigger) { _, _ in
            fireGrowthBloom(celebrate: false)
        }
    }

    @ViewBuilder
    private func islandArtwork(for targetStage: SanctuaryStage) -> some View {
        if BundledAssetRegistry.hasImage(named: targetStage.assetName) {
            SanctuaryArtworkPortal(
                assetName: targetStage.assetName,
                size: size,
                shape: .rounded(cornerRadius),
                borderWidth: 0,
                paletteOverride: paletteOverride
            )
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.accentSurface)
                Image(systemName: targetStage.symbolName)
                    .font(.system(size: size * 0.24, weight: .semibold))
                    .foregroundStyle(palette.primaryAccent)
            }
        }
    }

    private func fireGrowthBloom(celebrate: Bool) {
        guard !reduceMotion else { return }
        let target = StageHydrologyProfile.profile(for: stage).wateringTarget
        rippleOrigin = CGPoint(x: size * target.x, y: size * target.y)
        growthTriggerDate = .now
        rippleTriggerDate = .now
        wateringTriggerDate = .now

        withAnimation(SanctuaryMotion.snappy) {
            stageBloomScale = celebrate ? 1.045 : 1.028
        } completion: {
            withAnimation(SanctuaryMotion.celebrate) {
                stageBloomScale = 1.0
            }
        }
    }
}

// MARK: - Live Flowing Waterfalls, Pond Ripples, Watering Shower & XP Sprout Buds

private struct SanctuaryWaterAndGrowthLayer: View {
    let profile: StageHydrologyProfile
    let elapsed: Double
    let stageProgress: Double
    let growthElapsed: Double
    let wateringElapsed: Double
    let isEvening: Bool
    let isCompact: Bool

    private struct SparkSeed {
        let x: Double
        let y: Double
        let speed: Double
        let phase: Double
        let radius: Double
        let warm: Bool
    }

    private static let ambientSeeds: [SparkSeed] = (0..<12).map { i in
        let d = Double(i)
        return SparkSeed(
            x: 0.12 + ((d * 0.6180339) + 0.09).truncatingRemainder(dividingBy: 0.76),
            y: 0.14 + ((d * 0.3819660) + 0.11).truncatingRemainder(dividingBy: 0.74),
            speed: 0.035 + Double(i % 4) * 0.011,
            phase: d * 1.41,
            radius: 1.7 + Double(i % 3) * 0.75,
            warm: i.isMultiple(of: 2)
        )
    }

    private static let burstSeeds: [SparkSeed] = (0..<16).map { i in
        let d = Double(i)
        let angle = (d / 16.0) * .pi * 2.0 + 0.19
        return SparkSeed(
            x: 0.5 + cos(angle) * (0.08 + Double(i % 4) * 0.06),
            y: 0.62 + sin(angle) * 0.08,
            speed: 0.24 + Double(i % 5) * 0.06,
            phase: angle,
            radius: 2.1 + Double(i % 3) * 0.85,
            warm: i % 3 == 0
        )
    }

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }

            // 1. Real continuously flowing waterfalls, bamboo spout streams, droplets & splash mist
            drawFlowingWaterfalls(in: &context, size: size)

            // 2. Warm lantern flicker accents (Stages 2, 4, 5, 6)
            drawLanternFlickers(in: &context, size: size)

            // 3. Detailed hand-drawn botanical leaves & 5-petal blooming lotuses
            drawBotanicalProgressBuds(in: &context, size: size)

            // 4. Sculpted ceramic watering stream, teardrop droplets & micro-splash mist
            if wateringElapsed >= 0.0 && wateringElapsed < 1.85 {
                drawWateringShower(in: &context, size: size)
            }

            // 5. Ambient fireflies / daylight motes
            drawAmbientMotes(in: &context, size: size)

            // 6. Rising growth sparkle burst on stage evolution / nurture
            if growthElapsed >= 0.0 && growthElapsed < 1.6 {
                drawGrowthBurst(in: &context, size: size)
            }
        }
    }

    private func drawFlowingWaterfalls(in context: inout GraphicsContext, size: CGSize) {
        let waterCore = isEvening ? Color(hex: 0xBDF8F1) : Color.white
        let waterAqua = isEvening ? Color(hex: 0x4FD1C5) : Color(hex: 0xA8E6DC)

        for stream in profile.streams {
            let top = CGPoint(x: stream.top.x * size.width, y: stream.top.y * size.height)
            let bottom = CGPoint(x: stream.bottom.x * size.width, y: stream.bottom.y * size.height)
            let streamW = max(2.2, stream.width * size.width)
            let count = isCompact ? max(2, stream.ribbonCount / 2) : stream.ribbonCount

            // Continuous silky falling ribbons rushing smoothly downward
            for i in 0..<count {
                let norm = count == 1 ? 0.5 : Double(i) / Double(count - 1)
                let laneOffset = CGFloat(norm - 0.5) * streamW * 0.85
                let speed = stream.speed * (0.85 + Double(i % 3) * 0.16)
                let t = (elapsed * speed + Double(i) * 0.31).truncatingRemainder(dividingBy: 1.0)

                let segStart = max(0.0, t - 0.32)
                let segEnd = min(1.0, t + 0.08)
                guard segEnd > segStart else { continue }

                let p0 = pointAlongStream(top: top, bottom: bottom, u: segStart, laneOffset: laneOffset, curved: stream.isCurvedArc)
                let p1 = pointAlongStream(top: top, bottom: bottom, u: segEnd, laneOffset: laneOffset, curved: stream.isCurvedArc)

                var ribbon = Path()
                ribbon.move(to: p0)
                if stream.isCurvedArc {
                    let mid = pointAlongStream(top: top, bottom: bottom, u: (segStart + segEnd) * 0.5, laneOffset: laneOffset, curved: true)
                    ribbon.addQuadCurve(to: p1, control: mid)
                } else {
                    ribbon.addLine(to: p1)
                }

                let ribbonAlpha = sin(t * .pi) * (i.isMultiple(of: 2) ? 0.72 : 0.48)
                let strokeW = max(1.0, streamW * (i.isMultiple(of: 2) ? 0.18 : 0.13))
                context.stroke(
                    ribbon,
                    with: .linearGradient(
                        Gradient(colors: [waterAqua.opacity(0.0), waterCore.opacity(ribbonAlpha), waterAqua.opacity(0.0)]),
                        startPoint: p0,
                        endPoint: p1
                    ),
                    style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
                )
            }

            // Falling spray droplets & foam mist at waterfall impact base
            let dropCount = isCompact ? 4 : 9
            for d in 0..<dropCount {
                let phase = (elapsed * stream.speed * 1.15 + Double(d) * 0.173).truncatingRemainder(dividingBy: 1.0)
                let spread = CGFloat(sin(Double(d) * 2.4)) * streamW * 0.55
                let pt = pointAlongStream(top: top, bottom: bottom, u: phase, laneOffset: spread, curved: stream.isCurvedArc)
                let r = max(0.9, (isCompact ? 1.0 : 1.55) * CGFloat(1.0 - phase * 0.35))
                let alpha = sin(phase * .pi) * 0.72
                context.fill(
                    Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                    with: .color(waterCore.opacity(alpha))
                )
            }

            // Animated foaming splash cloud at the bottom of the waterfall
            let mistPulse = 0.84 + 0.16 * sin(elapsed * 3.8 + Double(stream.top.x * 10))
            let mistW = streamW * 2.2 * CGFloat(mistPulse)
            let mistH = max(5, streamW * 0.85 * CGFloat(mistPulse))
            let mistRect = CGRect(x: bottom.x - mistW * 0.5, y: bottom.y - mistH * 0.5, width: mistW, height: mistH)
            context.fill(
                Path(ellipseIn: mistRect),
                with: .radialGradient(
                    Gradient(colors: [waterCore.opacity(isEvening ? 0.42 : 0.52), waterAqua.opacity(0.14), .clear]),
                    center: bottom,
                    startRadius: 1,
                    endRadius: mistW * 0.55
                )
            )
        }
    }

    private func pointAlongStream(top: CGPoint, bottom: CGPoint, u: Double, laneOffset: CGFloat, curved: Bool) -> CGPoint {
        let t = CGFloat(u)
        let x = top.x + (bottom.x - top.x) * t + laneOffset
        let arcLift: CGFloat = curved ? -sin(t * .pi) * abs(bottom.y - top.y) * 0.22 : 0
        let y = top.y + (bottom.y - top.y) * t + arcLift
        return CGPoint(x: x, y: y)
    }

    private func drawLanternFlickers(in context: inout GraphicsContext, size: CGSize) {
        let baseAlpha = isEvening ? 0.52 : 0.20
        for (idx, ptNorm) in profile.lanternPoints.enumerated() {
            let pt = CGPoint(x: ptNorm.x * size.width, y: ptNorm.y * size.height)
            let flicker = 0.78 + 0.22 * sin(elapsed * 3.1 + Double(idx) * 1.9)
            let r = (isCompact ? 7.0 : 15.0) * CGFloat(flicker)
            let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
            context.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFFD07B).opacity(baseAlpha * flicker), .clear]),
                    center: pt,
                    startRadius: 1,
                    endRadius: r
                )
            )
        }
    }

    private func drawBotanicalProgressBuds(in context: inout GraphicsContext, size: CGSize) {
        for (idx, bud) in profile.buds.enumerated() {
            guard stageProgress >= bud.threshold else { continue }
            let openRatio = min(1.0, (stageProgress - bud.threshold) / 0.22)
            let breeze = sin(elapsed * 1.9 + Double(idx) * 1.7) * 0.08
            let waterSurge = (wateringElapsed >= 0 && wateringElapsed < 1.85)
                ? (1.0 + 0.24 * sin((wateringElapsed / 1.85) * .pi)) : 1.0
            let scale = CGFloat(openRatio * waterSurge)
            let center = CGPoint(x: bud.position.x * size.width, y: bud.position.y * size.height)
            let leafLen: CGFloat = (isCompact ? 7.5 : 14.5) * scale
            let tint = Color(hex: bud.tintHex)

            // Delicate botanical radiance halo
            let haloR = leafLen * 1.35
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - haloR, y: center.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(colors: [tint.opacity(isEvening ? 0.28 : 0.18), .clear]),
                    center: center,
                    startRadius: 1,
                    endRadius: haloR
                )
            )

            if bud.isLotus {
                drawPaintedLotus(in: &context, center: center, radius: leafLen * 0.82, tint: tint, tilt: CGFloat(breeze))
            } else {
                // Twin detailed botanical leaves emerging from a fine stem with central midrib + side veins
                var stem = Path()
                stem.move(to: CGPoint(x: center.x, y: center.y + leafLen * 0.45))
                stem.addQuadCurve(to: center, control: CGPoint(x: center.x + CGFloat(breeze) * 12, y: center.y + leafLen * 0.22))
                context.stroke(stem, with: .color(Color(hex: 0x166534).opacity(0.85)), style: StrokeStyle(lineWidth: isCompact ? 0.9 : 1.5, lineCap: .round))

                drawPaintedLeaf(
                    in: &context,
                    base: center,
                    length: leafLen,
                    width: leafLen * 0.46,
                    angle: -0.68 + CGFloat(breeze),
                    baseColor: Color(hex: 0x15803D),
                    tipColor: tint
                )
                drawPaintedLeaf(
                    in: &context,
                    base: center,
                    length: leafLen * 0.86,
                    width: leafLen * 0.42,
                    angle: 0.62 + CGFloat(breeze * 0.85),
                    baseColor: Color(hex: 0x166534),
                    tipColor: Color(hex: 0x86EFAC)
                )
            }
        }
    }

    private func drawPaintedLeaf(
        in context: inout GraphicsContext,
        base: CGPoint,
        length: CGFloat,
        width: CGFloat,
        angle: CGFloat,
        baseColor: Color,
        tipColor: Color
    ) {
        let ux = sin(angle)
        let uy = -cos(angle)
        let nx = cos(angle)
        let ny = sin(angle)

        let tip = CGPoint(x: base.x + ux * length, y: base.y + uy * length)
        let ctrlL1 = CGPoint(x: base.x + ux * length * 0.34 - nx * width, y: base.y + uy * length * 0.34 - ny * width)
        let ctrlL2 = CGPoint(x: base.x + ux * length * 0.78 - nx * width * 0.42, y: base.y + uy * length * 0.78 - ny * width * 0.42)
        let ctrlR1 = CGPoint(x: base.x + ux * length * 0.34 + nx * width, y: base.y + uy * length * 0.34 + ny * width)
        let ctrlR2 = CGPoint(x: base.x + ux * length * 0.78 + nx * width * 0.42, y: base.y + uy * length * 0.78 + ny * width * 0.42)

        var leaf = Path()
        leaf.move(to: base)
        leaf.addCurve(to: tip, control1: ctrlL1, control2: ctrlL2)
        leaf.addCurve(to: base, control1: ctrlR2, control2: ctrlR1)
        leaf.closeSubpath()

        context.fill(
            leaf,
            with: .linearGradient(Gradient(colors: [baseColor.opacity(0.95), tipColor.opacity(0.96)]), startPoint: base, endPoint: tip)
        )
        context.stroke(leaf, with: .color(Color(hex: 0x0F4C2E).opacity(0.55)), style: StrokeStyle(lineWidth: isCompact ? 0.6 : 0.9))

        // Midrib vein & two fine lateral veins
        var veins = Path()
        veins.move(to: base)
        veins.addLine(to: CGPoint(x: base.x + ux * length * 0.86, y: base.y + uy * length * 0.86))
        for frac in [0.35, 0.60] as [CGFloat] {
            let m = CGPoint(x: base.x + ux * length * frac, y: base.y + uy * length * frac)
            veins.move(to: m)
            veins.addLine(to: CGPoint(x: m.x + ux * length * 0.16 - nx * width * 0.45, y: m.y + uy * length * 0.16 - ny * width * 0.45))
            veins.move(to: m)
            veins.addLine(to: CGPoint(x: m.x + ux * length * 0.16 + nx * width * 0.45, y: m.y + uy * length * 0.16 + ny * width * 0.45))
        }
        context.stroke(veins, with: .color(Color.white.opacity(0.45)), style: StrokeStyle(lineWidth: isCompact ? 0.5 : 0.75, lineCap: .round))
    }

    private func drawPaintedLotus(in context: inout GraphicsContext, center: CGPoint, radius: CGFloat, tint: Color, tilt: CGFloat) {
        let petals: [(CGFloat, CGFloat, CGFloat)] = [
            (-1.05, 0.82, 0.36), (1.05, 0.82, 0.36),
            (-0.52, 0.95, 0.38), (0.52, 0.95, 0.38),
            (0.0, 1.08, 0.40)
        ]
        for (a, lMul, wMul) in petals {
            drawPaintedLeaf(
                in: &context,
                base: CGPoint(x: center.x, y: center.y + radius * 0.35),
                length: radius * lMul,
                width: radius * wMul,
                angle: a + tilt,
                baseColor: tint.opacity(0.88),
                tipColor: Color.white.opacity(0.95)
            )
        }
        let coreR = max(1.6, radius * 0.22)
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - coreR, y: center.y + radius * 0.08 - coreR, width: coreR * 2, height: coreR * 2)),
            with: .color(Color(hex: 0xFDE047).opacity(0.94))
        )
    }

    private func drawWateringShower(in context: inout GraphicsContext, size: CGSize) {
        let duration = 1.85
        let env = sin(min(1.0, wateringElapsed / duration) * .pi)
        let target = CGPoint(x: profile.wateringTarget.x * size.width, y: profile.wateringTarget.y * size.height)

        // Sculpted ceramic spout hovering gently above & left of the watering target
        let spout = CGPoint(
            x: max(size.width * 0.14, target.x - size.width * 0.20),
            y: max(size.height * 0.10, target.y - size.height * 0.25)
        )

        // Minimalist tilted sage-ceramic pitcher silhouette
        if !isCompact {
            let tiltAngle = CGFloat(0.45 + 0.16 * env)
            var pitcher = Path()
            let bodyCenter = CGPoint(x: spout.x - 16, y: spout.y - 10)
            pitcher.addEllipse(in: CGRect(x: bodyCenter.x - 13, y: bodyCenter.y - 10, width: 26, height: 20))
            var neck = Path()
            neck.move(to: CGPoint(x: bodyCenter.x + 8, y: bodyCenter.y - 2))
            neck.addLine(to: spout)
            context.fill(pitcher, with: .color(Color(hex: 0x1B6B56).opacity(0.86 * env)))
            context.stroke(pitcher, with: .color(Color.white.opacity(0.55 * env)), style: StrokeStyle(lineWidth: 1.0))
            context.stroke(neck, with: .color(Color(hex: 0x2E8B71).opacity(0.92 * env)), style: StrokeStyle(lineWidth: 4.0 + tiltAngle, lineCap: .round))
        }

        // 3 silky parabolic pouring water arcs from spout onto the greenery
        let streamCount = isCompact ? 2 : 3
        for s in 0..<streamCount {
            let spread = CGFloat(s - 1) * (isCompact ? 4.5 : 8.5)
            let endPt = CGPoint(x: target.x + spread, y: target.y + abs(spread) * 0.25)
            let ctrl = CGPoint(x: spout.x + (endPt.x - spout.x) * 0.65, y: spout.y - (isCompact ? 2 : 5))

            var arc = Path()
            arc.move(to: spout)
            arc.addQuadCurve(to: endPt, control: ctrl)
            context.stroke(
                arc,
                with: .linearGradient(
                    Gradient(colors: [Color(hex: 0xCCFBF1).opacity(0.88 * env), Color(hex: 0x5EEAD4).opacity(0.58 * env), Color.white.opacity(0.25 * env)]),
                    startPoint: spout,
                    endPoint: endPt
                ),
                style: StrokeStyle(lineWidth: (isCompact ? 1.4 : 2.3) - CGFloat(abs(s - 1)) * 0.4, lineCap: .round)
            )
        }

        // 14 real teardrop-shaped crystal droplets sliding along the pouring parabola + micro-splash beads
        let dropCount = isCompact ? 7 : 14
        for i in 0..<dropCount {
            let t = (wateringElapsed * 1.45 + Double(i) * 0.14).truncatingRemainder(dividingBy: 1.0)
            let spread = CGFloat(sin(Double(i) * 2.3)) * (isCompact ? 8 : 16)
            let endPt = CGPoint(x: target.x + spread, y: target.y + CGFloat(cos(Double(i) * 1.7)) * 4)
            let ctrl = CGPoint(x: spout.x + (endPt.x - spout.x) * 0.68, y: spout.y - 3)
            let u = CGFloat(t)
            let inv = 1 - u
            let px = inv * inv * spout.x + 2 * inv * u * ctrl.x + u * u * endPt.x
            let py = inv * inv * spout.y + 2 * inv * u * ctrl.y + u * u * endPt.y
            let alpha = sin(t * .pi) * env * 0.94

            let r: CGFloat = isCompact ? 1.8 : 2.9
            var drop = Path()
            drop.move(to: CGPoint(x: px, y: py - r * 1.9))
            drop.addQuadCurve(to: CGPoint(x: px + r, y: py + r * 0.35), control: CGPoint(x: px + r * 0.9, y: py - r * 0.4))
            drop.addArc(center: CGPoint(x: px, y: py + r * 0.35), radius: r, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            drop.addQuadCurve(to: CGPoint(x: px, y: py - r * 1.9), control: CGPoint(x: px - r * 0.9, y: py - r * 0.4))
            drop.closeSubpath()

            context.fill(drop, with: .color(Color(hex: 0xA7F3D0).opacity(alpha)))
            context.fill(
                Path(ellipseIn: CGRect(x: px - r * 0.35, y: py - r * 0.1, width: r * 0.55, height: r * 0.55)),
                with: .color(Color.white.opacity(alpha * 0.9))
            )
        }

        // Soft mist spray & tiny bouncing water beads where water hits the foliage (zero harsh oval rings!)
        let mistR = (isCompact ? 14.0 : 26.0) * CGFloat(0.75 + 0.25 * env)
        context.fill(
            Path(ellipseIn: CGRect(x: target.x - mistR, y: target.y - mistR * 0.55, width: mistR * 2, height: mistR * 1.1)),
            with: .radialGradient(
                Gradient(colors: [Color.white.opacity(0.42 * env), Color(hex: 0x99F6E4).opacity(0.16 * env), .clear]),
                center: target,
                startRadius: 1,
                endRadius: mistR
            )
        )
        for b in 0..<(isCompact ? 4 : 8) {
            let phase = (wateringElapsed * 2.1 + Double(b) * 0.19).truncatingRemainder(dividingBy: 1.0)
            let dir: CGFloat = (b % 2 == 0 ? 1 : -1) * CGFloat(5 + (b % 4) * 5)
            let bx = target.x + dir * CGFloat(phase)
            let by = target.y - CGFloat(sin(phase * .pi) * (isCompact ? 7 : 13))
            let br: CGFloat = (isCompact ? 1.1 : 1.8) * CGFloat(1 - phase * 0.4)
            context.fill(
                Path(ellipseIn: CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)),
                with: .color(Color.white.opacity(sin(phase * .pi) * env * 0.85))
            )
        }
    }

    private func drawAmbientMotes(in context: inout GraphicsContext, size: CGSize) {
        let count = isCompact ? 5 : Self.ambientSeeds.count
        for seed in Self.ambientSeeds.prefix(count) {
            let rawY = (seed.y - elapsed * seed.speed).truncatingRemainder(dividingBy: 1.0)
            let yFrac = rawY < 0 ? rawY + 1.0 : rawY
            let sway = sin(elapsed * 0.9 + seed.phase) * (isCompact ? 4.0 : 8.0)
            let pt = CGPoint(x: seed.x * size.width + sway, y: yFrac * size.height)
            let pulse = 0.45 + 0.55 * sin(elapsed * 2.2 + seed.phase)

            let color: Color = isEvening
                ? (seed.warm ? Color(hex: 0xFFBC5C) : Color(hex: 0x34C698))
                : (seed.warm ? Color.white : Color(hex: 0xD4F5E9))
            let baseAlpha = isEvening ? 0.72 : 0.44

            let haloR = seed.radius * 2.4
            context.fill(
                Path(ellipseIn: CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .color(color.opacity(baseAlpha * 0.28 * pulse))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: pt.x - seed.radius, y: pt.y - seed.radius, width: seed.radius * 2, height: seed.radius * 2)),
                with: .color(color.opacity(baseAlpha * pulse))
            )
        }
    }

    private func drawGrowthBurst(in context: inout GraphicsContext, size: CGSize) {
        let t = growthElapsed / 1.6
        let fade = sin(min(1.0, t) * .pi)
        for seed in Self.burstSeeds {
            let spreadX = cos(seed.phase) * t * size.width * 0.18
            let riseY = t * seed.speed * size.height * 1.45
            let px = seed.x * size.width + spreadX
            let py = seed.y * size.height - riseY
            let r = seed.radius * (1.15 - 0.45 * t)
            let tint = seed.warm ? Color(hex: 0xFFD27D) : Color(hex: 0x34C698)
            context.fill(
                Path(ellipseIn: CGRect(x: px - r * 2.2, y: py - r * 2.2, width: r * 4.4, height: r * 4.4)),
                with: .color(tint.opacity(0.32 * fade))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                with: .color(tint.opacity(0.92 * fade))
            )
        }
    }

    private func drawMistWisp(
        in context: inout GraphicsContext,
        size: CGSize,
        progress: Double,
        yFrac: Double,
        opacity: Double
    ) {
        let w = size.width * 0.72
        let h = size.height * 0.15
        let x = -w + progress * (size.width + w * 1.2)
        let y = size.height * yFrac - h * 0.5
        let rect = CGRect(x: x, y: y, width: w, height: h)
        let edgeAlpha = sin(progress * .pi) * opacity
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [Color.white.opacity(edgeAlpha), .clear]),
                center: CGPoint(x: rect.midX, y: rect.midY),
                startRadius: 2,
                endRadius: w * 0.5
            )
        )
    }
}

private struct ConditionalIslandGyroTilt: ViewModifier {
    let enabled: Bool
    let size: CGFloat
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if enabled {
            content.card3DTilt(
                maxTilt: size >= 200 ? 6 : 4,
                cornerRadius: cornerRadius,
                specularGlare: false,
                enableGyro: true
            )
        } else {
            content
        }
    }
}

private struct ConditionalIslandTapGesture: ViewModifier {
    let enabled: Bool
    let onTap: (CGPoint) -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.gesture(
                SpatialTapGesture(coordinateSpace: .local)
                    .onEnded { value in
                        onTap(value.location)
                    }
            )
        } else {
            content
        }
    }
}
