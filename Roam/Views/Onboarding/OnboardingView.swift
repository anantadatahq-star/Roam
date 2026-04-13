import SwiftUI
import AVFoundation
import Speech
import CoreLocation

struct OnboardingView: View {
    @Environment(\.theme) private var theme
    @Binding var isPresented: Bool

    @State private var step: OnboardingStep = .welcome
    @State private var locationManager = LocationManager.shared
    @State private var voiceService = VoiceService.shared
    @State private var isWorking = false

    var body: some View {
        ZStack {
            // Dark background with amber ambient
            LinearGradient(
                colors: [
                    theme.colors.background,
                    Color(red: 0.08, green: 0.05, blue: 0.02)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Ambient orb glow behind everything
            Circle()
                .fill(theme.colors.primaryGlow.opacity(0.6))
                .frame(width: 400, height: 400)
                .blur(radius: 80)
                .offset(y: -100)
                .ignoresSafeArea()

            VStack {
                Spacer()

                // Step content
                Group {
                    switch step {
                    case .welcome: welcomeStep
                    case .meetEcho: meetEchoStep
                    case .permissions: permissionsStep
                    case .ready: readyStep
                    }
                }
                .frame(maxWidth: .infinity)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .move(edge: .trailing)),
                    removal: .opacity.combined(with: .move(edge: .leading))
                ))

                Spacer()

                // Progress dots
                progressDots
                    .padding(.bottom, theme.spacing.xl)
            }
            .padding(.horizontal, theme.spacing.lg)
        }
        .animation(.smooth(duration: 0.4), value: step)
    }

    // MARK: - Steps

    private var welcomeStep: some View {
        VStack(spacing: theme.spacing.xl) {
            EchoOrbView(state: .idle, size: 180)
                .frame(height: 240)

            VStack(spacing: theme.spacing.sm) {
                Text("Roam")
                    .font(.system(size: 52, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)

                Text("A friend on a walk.")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(theme.colors.textSecondary)

                Text("Not a fitness app. Not a meditation app.")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.colors.textTertiary)
                    .padding(.top, 4)
            }

            primaryButton("Meet Echo") {
                step = .meetEcho
            }
            .padding(.top, theme.spacing.lg)
        }
    }

    private var meetEchoStep: some View {
        VStack(spacing: theme.spacing.xl) {
            EchoOrbView(state: .speaking, size: 160)
                .frame(height: 220)

            VStack(spacing: theme.spacing.md) {
                Text("Echo")
                    .font(.system(size: 44, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)

                Text("Your walking companion.")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(theme.colors.textSecondary)

                Text("Echo speaks out loud while you walk.\nAsk anything. Or just be quiet together.")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.colors.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            primaryButton("Next") {
                step = .permissions
            }
            .padding(.top, theme.spacing.lg)
        }
    }

    private var permissionsStep: some View {
        VStack(spacing: theme.spacing.xl) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(theme.colors.primary)
                .frame(height: 160)

            VStack(spacing: theme.spacing.md) {
                Text("Just two things")
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)

                permissionRow(
                    icon: "location.fill",
                    title: "Location",
                    subtitle: "So the map knows where you've been"
                )

                permissionRow(
                    icon: "mic.fill",
                    title: "Microphone",
                    subtitle: "So Echo can hear you when you talk"
                )
            }

            primaryButton(isWorking ? "..." : "Allow") {
                Task { await requestPermissions() }
            }
            .disabled(isWorking)
            .padding(.top, theme.spacing.lg)
        }
    }

    private var readyStep: some View {
        VStack(spacing: theme.spacing.xl) {
            EchoOrbView(state: .idle, size: 150)
                .frame(height: 200)

            VStack(spacing: theme.spacing.md) {
                Text("Ready to walk")
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)

                Text("Tap Start walking on the map whenever you're ready.")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, theme.spacing.lg)
            }

            primaryButton("Open the map") {
                completeOnboarding()
            }
            .padding(.top, theme.spacing.lg)
        }
    }

    // MARK: - Helpers

    private func permissionRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(theme.colors.primary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textTertiary)
            }
            Spacer()
        }
        .padding(.horizontal, theme.spacing.md)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.medium)
                .fill(theme.colors.surface)
        )
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [theme.colors.primaryLight, theme.colors.primary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .shadow(color: theme.colors.primary.opacity(0.5), radius: 12, y: 4)
        }
    }

    private var progressDots: some View {
        HStack(spacing: 8) {
            ForEach(OnboardingStep.allCases, id: \.self) { s in
                Circle()
                    .fill(s == step ? theme.colors.primary : theme.colors.textTertiary.opacity(0.3))
                    .frame(width: 6, height: 6)
                    .scaleEffect(s == step ? 1.4 : 1.0)
                    .animation(.smooth, value: step)
            }
        }
    }

    // MARK: - Actions

    @MainActor
    private func requestPermissions() async {
        isWorking = true
        locationManager.requestPermission()
        await voiceService.requestPermissions()
        _ = await NotificationService.shared.requestPermission()
        NotificationService.shared.scheduleDailyReminder()
        try? await Task.sleep(nanoseconds: 600_000_000)
        isWorking = false
        step = .ready
    }

    private func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        isPresented = false
    }
}

enum OnboardingStep: CaseIterable, Hashable {
    case welcome
    case meetEcho
    case permissions
    case ready
}

#Preview {
    OnboardingView(isPresented: .constant(true))
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
