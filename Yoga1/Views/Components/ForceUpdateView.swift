internal import SwiftUI

/// Blocking force-update screen (WorkoutTracker / FoodTracker pattern, Yoga styling).
struct ForceUpdateView: View {
    @State private var appear = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Circle()
                .fill(Color.mint.opacity(0.18))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: -60, y: -180)
                .scaleEffect(pulse ? 1.05 : 0.95)

            Circle()
                .fill(Color.indigo.opacity(0.16))
                .frame(width: 240, height: 240)
                .blur(radius: 60)
                .offset(x: 80, y: 220)

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [.mint.opacity(0.25), .teal.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 140, height: 140)
                        .scaleEffect(pulse ? 1.06 : 0.96)
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                }

                VStack(spacing: 12) {
                    Text("Time to Update!")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(L("update.force.body"))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
                .overlay(
                    RoundedRectangle(cornerRadius: 28)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
                )
                .padding(.horizontal, 24)

                Spacer()

                Button {
                    HapticsManager.shared.playSuccess()
                    VersionManager.shared.openAppStore()
                } label: {
                    Label("Update Now", systemImage: "icloud.and.arrow.down.fill")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            LinearGradient(colors: [.mint, .teal], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: Capsule()
                        )
                }
                .buttonStyle(.tactile)
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
            }
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 20)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appear = true }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

#Preview {
    ForceUpdateView()
}
