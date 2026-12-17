internal import SwiftUI

/// Blocking force-update screen (WorkoutTracker / FoodTracker pattern, Yoga styling).
struct ForceUpdateView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var appear = false
    @State private var pulse = false

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [palette.primaryAccent.opacity(0.25), palette.secondaryAccent.opacity(0.2)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 140, height: 140)
                        .scaleEffect(pulse && !reduceMotion ? 1.06 : 0.96)
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [palette.primaryAccent, palette.secondaryAccent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }

                VStack(spacing: 12) {
                    Text("Time to Update!")
                        .font(SanctuaryFont.serifDisplay(30))
                        .foregroundStyle(palette.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(L("update.force.body"))
                        .font(SanctuaryFont.roundedBody(15))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .padding(24)
                .sanctuaryGlass(cornerRadius: 28)
                .padding(.horizontal, 24)

                Spacer()

                Button {
                    HapticsManager.shared.playSuccess()
                    VersionManager.shared.openAppStore()
                } label: {
                    Label("Update Now", systemImage: "icloud.and.arrow.down.fill")
                        .font(SanctuaryFont.roundedTitle(17))
                        .foregroundStyle(ctaForeground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            LinearGradient(
                                colors: [palette.primaryAccent, palette.primaryAccent.opacity(0.86)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Capsule()
                        )
                        .shadow(color: palette.primaryAccent.opacity(0.32), radius: 10, y: 4)
                }
                .buttonStyle(.tactile)
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
        }
        .onAppear {
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.easeOut(duration: 0.5)) { appear = true }
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { pulse = true }
            }
        }
    }
}

#Preview {
    ForceUpdateView()
        .environment(ThemeManager.shared)
}
