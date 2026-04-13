import SwiftUI

/// Echo's animated breathing orb.
/// - Idle: slow breathing (scale 0.92 ↔ 1.0 over 3s)
/// - Speaking: faster pulse (scale 0.95 ↔ 1.08 over 0.6s)
/// - Listening: ring expands outward
struct EchoOrbView: View {
    @Environment(\.theme) private var theme
    var state: EchoOrbState = .idle
    var size: CGFloat = 180

    @State private var breathe = false
    @State private var speakPulse = false
    @State private var listenRing = false

    var body: some View {
        ZStack {
            // Outer glow halo
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            theme.colors.primaryGlow,
                            theme.colors.primaryGlow.opacity(0.2),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.3,
                        endRadius: size * 0.85
                    )
                )
                .frame(width: size * 1.6, height: size * 1.6)
                .blur(radius: 20)
                .scaleEffect(breathe ? 1.08 : 1.0)
                .animation(
                    .easeInOut(duration: 3.0).repeatForever(autoreverses: true),
                    value: breathe
                )

            // Listening ring (expands outward)
            if state == .listening {
                Circle()
                    .stroke(theme.colors.primary, lineWidth: 2)
                    .frame(width: size, height: size)
                    .scaleEffect(listenRing ? 1.4 : 1.0)
                    .opacity(listenRing ? 0.0 : 0.7)
                    .animation(
                        .easeOut(duration: 1.4).repeatForever(autoreverses: false),
                        value: listenRing
                    )
                Circle()
                    .stroke(theme.colors.primary, lineWidth: 2)
                    .frame(width: size, height: size)
                    .scaleEffect(listenRing ? 1.7 : 1.2)
                    .opacity(listenRing ? 0.0 : 0.4)
                    .animation(
                        .easeOut(duration: 1.4).delay(0.5).repeatForever(autoreverses: false),
                        value: listenRing
                    )
            }

            // Main orb — radial gradient from warm core to darker edge
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            theme.colors.echoOrbCore,
                            theme.colors.echoOrbHalo,
                            theme.colors.echoOrbOuter
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: size / 2
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    // Inner highlight — gives it a pearlescent feel
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.3), .clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .frame(width: size * 0.7, height: size * 0.7)
                        .offset(y: -size * 0.1)
                        .blendMode(.screen)
                )
                .scaleEffect(scaleForState)
                .animation(animationForState, value: scaleForState)
        }
        .onAppear {
            breathe = true
            if state == .speaking { speakPulse = true }
            if state == .listening { listenRing = true }
        }
        .onChange(of: state) { _, newState in
            speakPulse = (newState == .speaking)
            listenRing = (newState == .listening)
        }
    }

    private var scaleForState: CGFloat {
        switch state {
        case .idle:
            return breathe ? 1.0 : 0.96
        case .speaking:
            return speakPulse ? 1.08 : 0.95
        case .listening:
            return 1.0
        case .thinking:
            return breathe ? 1.02 : 0.98
        }
    }

    private var animationForState: Animation {
        switch state {
        case .idle:
            return .easeInOut(duration: 3.0).repeatForever(autoreverses: true)
        case .speaking:
            return .easeInOut(duration: 0.55).repeatForever(autoreverses: true)
        case .listening:
            return .easeInOut(duration: 0.4)
        case .thinking:
            return .easeInOut(duration: 1.5).repeatForever(autoreverses: true)
        }
    }
}

enum EchoOrbState: Equatable {
    case idle
    case speaking
    case listening
    case thinking
}

#Preview {
    VStack(spacing: 40) {
        EchoOrbView(state: .idle)
        EchoOrbView(state: .speaking)
        EchoOrbView(state: .listening)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black)
    .environment(\.theme, ThemeManager.shared)
}
