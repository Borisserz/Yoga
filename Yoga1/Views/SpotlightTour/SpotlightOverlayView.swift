internal import SwiftUI
import UIKit

extension View {
    func yogaSpotlightTarget(step: YogaSpotlightStep) -> some View {
        background(
            GeometryReader { geo in
                Color.clear.preference(
                    key: YogaSpotlightFramePreferenceKey.self,
                    value: [step: geo.frame(in: .global)]
                )
            }
        )
    }
}

// MARK: - Live UITabBar Probe for All 5 Tabs

private struct YogaTabBarSpotlightProbe: UIViewRepresentable {
    let totalTabs: Int
    let onFrames: @MainActor ([Int: CGRect]) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.totalTabs = totalTabs
        view.onFrames = onFrames
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.totalTabs = totalTabs
        uiView.onFrames = onFrames
        uiView.measureIfPossible()
    }

    final class ProbeView: UIView {
        var totalTabs: Int = 5
        var onFrames: (@MainActor ([Int: CGRect]) -> Void)?
        private var lastReportedFrames: [Int: CGRect] = [:]

        override func didMoveToWindow() {
            super.didMoveToWindow()
            measureIfPossible()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            measureIfPossible()
        }

        func measureIfPossible() {
            guard let window, bounds.width > 0, bounds.height > 0 else { return }
            guard let tabBar = findTabBar(in: window) else { return }
            let computed = computeTabItemRects(in: tabBar)
            guard !computed.isEmpty else { return }

            let hasChanged = computed.contains { idx, rect in
                guard let prev = lastReportedFrames[idx] else { return true }
                return abs(rect.minX - prev.minX) > 0.5 ||
                    abs(rect.minY - prev.minY) > 0.5 ||
                    abs(rect.width - prev.width) > 0.5 ||
                    abs(rect.height - prev.height) > 0.5
            }
            if hasChanged {
                lastReportedFrames = computed
                let callback = onFrames
                Task { @MainActor in
                    callback?(computed)
                }
            }
        }

        private func computeTabItemRects(in tabBar: UITabBar) -> [Int: CGRect] {
            let fullBarRect = tabBar.convert(tabBar.bounds, to: self)
            let bottomSafe = window?.safeAreaInsets.bottom ?? 0
            let highlightHeight: CGFloat
            let highlightCenterY: CGFloat
            if fullBarRect.height > 72 && bottomSafe > 0 {
                let activeBarHeight = fullBarRect.height - bottomSafe
                highlightHeight = min(52, max(44, activeBarHeight - 4))
                highlightCenterY = fullBarRect.minY + activeBarHeight / 2
            } else {
                highlightHeight = min(54, max(44, fullBarRect.height - 6))
                highlightCenterY = fullBarRect.midY
            }

            let count = max(tabBar.items?.count ?? totalTabs, 1)
            let slotWidth = fullBarRect.width / CGFloat(count)
            let highlightWidth = min(72, max(54, slotWidth - 8))
            var result: [Int: CGRect] = [:]
            for tabIdx in 0..<count {
                let centerX = fullBarRect.minX + slotWidth * (CGFloat(tabIdx) + 0.5)
                let rect = CGRect(
                    x: centerX - highlightWidth / 2,
                    y: highlightCenterY - highlightHeight / 2,
                    width: highlightWidth,
                    height: highlightHeight
                )
                if rect.width > 12, rect.height > 12 {
                    result[tabIdx] = rect
                }
            }
            return result
        }

        private func findTabBar(in root: UIView) -> UITabBar? {
            if let tabBar = root as? UITabBar, !tabBar.isHidden, tabBar.alpha > 0.01 {
                return tabBar
            }
            for subview in root.subviews {
                if let found = findTabBar(in: subview) {
                    return found
                }
            }
            return nil
        }
    }
}

// MARK: - Spotlight Overlay

struct YogaSpotlightOverlayView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var manager = YogaSpotlightTourManager.shared
    @State private var ringScale: CGFloat = 0.96

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)

        ZStack {
            if manager.isTourActive {
                YogaTabBarSpotlightProbe(totalTabs: 5) { frames in
                    if manager.tabFrames != frames {
                        manager.tabFrames = frames
                    }
                }
                .allowsHitTesting(false)
                .ignoresSafeArea()

                GeometryReader { screenGeo in
                    let activeRect = resolvedTargetRect(for: manager.currentStep)
                    if let targetRect = activeRect, targetRect.width > 10, targetRect.height > 10 {
                        let rawPadded = targetRect.insetBy(dx: -6, dy: -6)
                        let minTop = max(screenGeo.safeAreaInsets.top + 2, 16)
                        let maxBottom = screenGeo.size.height - max(screenGeo.safeAreaInsets.bottom + 2, 16)
                        let safeMaxTop = max(minTop, maxBottom - 24)
                        let clampedTop = min(max(rawPadded.minY, minTop), safeMaxTop)
                        let clampedBottom = max(clampedTop + 24, min(rawPadded.maxY, maxBottom))
                        let paddedRect = CGRect(
                            x: rawPadded.minX,
                            y: clampedTop,
                            width: rawPadded.width,
                            height: clampedBottom - clampedTop
                        )
                        let cornerRadius = manager.currentStep.ringCornerRadius(for: paddedRect)
                        let placement = cardPlacement(for: paddedRect, in: screenGeo)

                        ZStack(alignment: .topLeading) {
                            cutoutBackdrop(cutoutRect: paddedRect, cornerRadius: cornerRadius, palette: palette)

                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(palette.primaryAccent, lineWidth: 2.0)
                                .background(
                                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                        .stroke(Color.white.opacity(palette.isDark ? 0.25 : 0.45), lineWidth: 5)
                                )
                                .frame(width: paddedRect.width, height: paddedRect.height)
                                .scaleEffect(reduceMotion ? 1.0 : ringScale)
                                .position(x: paddedRect.midX, y: paddedRect.midY)
                                .onTapGesture {
                                    advanceWithHaptic()
                                }

                            VStack(spacing: 0) {
                                if placement.placeAbove {
                                    Spacer(minLength: placement.topMargin)
                                }

                                tourCard(palette: palette)
                                    .padding(.horizontal, 20)
                                    .padding(.top, placement.placeAbove ? 0 : placement.topPadding)
                                    .padding(.bottom, placement.placeAbove ? placement.bottomPadding : 0)

                                if !placement.placeAbove {
                                    Spacer(minLength: placement.bottomMargin)
                                }
                            }
                            .frame(width: screenGeo.size.width, height: screenGeo.size.height)
                        }
                    } else {
                        ZStack {
                            Color.black.opacity(palette.isDark ? 0.64 : 0.50)
                                .ignoresSafeArea()
                                .onTapGesture { advanceWithHaptic() }
                            tourCard(palette: palette)
                                .padding(.horizontal, 20)
                        }
                    }
                }
                .ignoresSafeArea()
                .transition(.opacity)
                .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84), value: manager.currentStep)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                        ringScale = 1.0
                    }
                }
                .onChange(of: manager.currentStep) { _, _ in
                    guard !reduceMotion else { return }
                    ringScale = 0.96
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                        ringScale = 1.0
                    }
                }
            }
        }
    }

    private func cutoutBackdrop(cutoutRect: CGRect, cornerRadius: CGFloat, palette: SanctuaryPalette) -> some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(palette.isDark ? 0.64 : 0.50)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .frame(width: cutoutRect.width, height: cutoutRect.height)
                .position(x: cutoutRect.midX, y: cutoutRect.midY)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .onTapGesture {
            advanceWithHaptic()
        }
    }

    private func resolvedTargetRect(for step: YogaSpotlightStep) -> CGRect? {
        if let tabSlot = step.highlightsTabBarSlot,
           let slotRect = manager.tabFrames[tabSlot],
           slotRect.width > 12,
           slotRect.height > 12 {
            return slotRect
        }
        return manager.targetFrames[step]
    }

    private struct SpotlightCardPlacement {
        let placeAbove: Bool
        let topPadding: CGFloat
        let bottomPadding: CGFloat
        let topMargin: CGFloat
        let bottomMargin: CGFloat
    }

    private func cardPlacement(
        for paddedRect: CGRect,
        in screenGeo: GeometryProxy
    ) -> SpotlightCardPlacement {
        let probedTabTop = manager.tabFrames.values.map(\.minY).min()
        let isBottomTabBar = probedTabTop.map { $0 > screenGeo.size.height * 0.5 } ?? true
        let topSafe = isBottomTabBar
            ? max(screenGeo.safeAreaInsets.top + 2, 58)
            : max(screenGeo.safeAreaInsets.top + 64, 90)
        let tabBarTop = (isBottomTabBar ? probedTabTop : nil)
            ?? (screenGeo.size.height - max(screenGeo.safeAreaInsets.bottom, 34) - 56)
        let bottomSafe = isBottomTabBar
            ? max(max(screenGeo.safeAreaInsets.bottom, 24), screenGeo.size.height - tabBarTop + 10)
            : max(screenGeo.safeAreaInsets.bottom, 24)

        let spaceAbove = max(0, paddedRect.minY - topSafe - 14)
        let spaceBelow = max(0, (screenGeo.size.height - bottomSafe) - paddedRect.maxY - 14)
        let placeAbove = spaceAbove > spaceBelow

        let maxCardTopBelow = max(topSafe, screenGeo.size.height - bottomSafe - 220)
        let clampedTopBelow = min(max(topSafe, paddedRect.maxY + 14), maxCardTopBelow)
        let rawBottomAbove = max(max(screenGeo.safeAreaInsets.bottom, 24), screenGeo.size.height - paddedRect.minY + 14)
        let maxBottomAbove = max(24, screenGeo.size.height - topSafe - 220)
        let clampedBottomAbove = min(rawBottomAbove, maxBottomAbove)

        return SpotlightCardPlacement(
            placeAbove: placeAbove,
            topPadding: clampedTopBelow,
            bottomPadding: clampedBottomAbove,
            topMargin: topSafe,
            bottomMargin: bottomSafe
        )
    }

    private func tourCard(palette: SanctuaryPalette) -> some View {
        YogaSpotlightCard(
            step: manager.currentStep,
            palette: palette,
            onNext: { advanceWithHaptic() },
            onPrev: {
                HapticsManager.shared.playLightImpact()
                manager.previousStep()
            },
            onSkip: {
                HapticsManager.shared.playLightImpact()
                manager.finishTour()
            }
        )
    }

    private func advanceWithHaptic() {
        HapticsManager.shared.playMediumImpact()
        manager.nextStep()
    }
}

private struct YogaSpotlightCard: View {
    let step: YogaSpotlightStep
    let palette: SanctuaryPalette
    let onNext: () -> Void
    let onPrev: () -> Void
    let onSkip: () -> Void

    private var isLastStep: Bool { step == YogaSpotlightStep.allCases.last }
    private var isFirstStep: Bool { step == YogaSpotlightStep.allCases.first }

    var body: some View {
        let activeFg: Color = palette.isDark ? .black : .white

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                ForEach(YogaSpotlightStep.allCases) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? palette.primaryAccent : palette.border)
                        .frame(height: 3)
                }
            }

            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(palette.primaryAccent.opacity(0.18))
                        .frame(width: 34, height: 34)
                    Image(systemName: step.icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.primaryAccent)
                }

                Text(step.title)
                    .font(SanctuaryFont.serifTitle(18))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                Spacer()

                Text(step.tag)
                    .font(SanctuaryFont.roundedCaption(11).monospacedDigit())
                    .foregroundStyle(palette.textSecondary)
            }

            Text(step.description)
                .font(SanctuaryFont.roundedBody(13))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(3)

            HStack(spacing: 10) {
                Button(action: onSkip) {
                    Text("Skip")
                        .font(SanctuaryFont.roundedCaption(13))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(minHeight: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                if !isFirstStep {
                    Button(action: onPrev) {
                        Text("Back")
                            .font(SanctuaryFont.roundedTitle(13))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(palette.elevatedSurface, in: Capsule())
                            .overlay(Capsule().strokeBorder(palette.border, lineWidth: 1))
                    }
                    .buttonStyle(.tactile)
                }

                Button(action: onNext) {
                    Text(isLastStep ? "Start Practicing" : "Next")
                        .font(SanctuaryFont.roundedTitle(13))
                        .foregroundStyle(activeFg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(palette.primaryAccent, in: Capsule())
                        .shadow(color: palette.primaryAccent.opacity(0.28), radius: 8, y: 3)
                }
                .buttonStyle(.tactile)
            }
        }
        .padding(18)
        .frame(maxWidth: 420)
        .sanctuaryGlass(cornerRadius: 24)
    }
}
