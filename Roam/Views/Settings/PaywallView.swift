import SwiftUI

struct PaywallView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPlan: PlanOption = .annual

    var body: some View {
        ZStack {
            // Background with amber glow
            LinearGradient(
                colors: [
                    theme.colors.background,
                    Color(red: 0.10, green: 0.06, blue: 0.02),
                    theme.colors.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(theme.colors.primaryGlow.opacity(0.4))
                .frame(width: 340, height: 340)
                .blur(radius: 80)
                .offset(x: -100, y: -200)
                .ignoresSafeArea()

            Circle()
                .fill(theme.colors.primaryGlow.opacity(0.3))
                .frame(width: 260, height: 260)
                .blur(radius: 70)
                .offset(x: 140, y: 250)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Close button
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.colors.textTertiary)
                            .frame(width: 32, height: 32)
                            .background(theme.colors.surfaceSecondary)
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.sm)

                ScrollView {
                    VStack(spacing: theme.spacing.lg) {
                        // Hero
                        VStack(spacing: theme.spacing.sm) {
                            EchoOrbView(state: .idle, size: 100)
                                .frame(height: 140)

                            Text("Roam+")
                                .font(.system(size: 44, weight: .bold, design: .serif))
                                .foregroundStyle(theme.colors.textPrimary)

                            Text("More Echo. More walks. More map.")
                                .font(.system(size: 15))
                                .foregroundStyle(theme.colors.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, theme.spacing.md)

                        // Features
                        VStack(spacing: 10) {
                            featureRow(icon: "waveform.circle.fill", title: "Unlimited Echo", subtitle: "Talk as much as you want")
                            featureRow(icon: "map.fill", title: "Detailed map export", subtitle: "Download your map as a print-quality image")
                            featureRow(icon: "person.2.fill", title: "Unlimited groups", subtitle: "Walk with friends, share the map")
                            featureRow(icon: "paintbrush.fill", title: "Custom themes", subtitle: "Your fog, your colors")
                            featureRow(icon: "chart.line.uptrend.xyaxis", title: "Deep stats", subtitle: "Weekly, monthly, yearly patterns")
                            featureRow(icon: "heart.fill", title: "Support a small team", subtitle: "Built by walkers, for walkers")
                        }
                        .padding(.horizontal, theme.spacing.md)

                        // Plans
                        VStack(spacing: 10) {
                            planCard(.annual)
                            planCard(.monthly)
                        }
                        .padding(.horizontal, theme.spacing.md)

                        // CTA
                        Button {
                            // TODO: Trigger StoreKit purchase
                        } label: {
                            HStack(spacing: 8) {
                                Text("Unlock Roam+")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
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
                            .shadow(color: theme.colors.primary.opacity(0.6), radius: 16, y: 6)
                        }
                        .padding(.horizontal, theme.spacing.md)

                        // Fine print
                        VStack(spacing: 4) {
                            Text(selectedPlan == .annual ? "$29.99/year — billed annually" : "$4.99/month")
                                .font(.system(size: 12))
                                .foregroundStyle(theme.colors.textTertiary)

                            HStack(spacing: 4) {
                                Button("Terms") {}.font(.system(size: 11)).foregroundStyle(theme.colors.textTertiary)
                                Text("·").foregroundStyle(theme.colors.textTertiary)
                                Button("Privacy") {}.font(.system(size: 11)).foregroundStyle(theme.colors.textTertiary)
                                Text("·").foregroundStyle(theme.colors.textTertiary)
                                Button("Restore") {}.font(.system(size: 11)).foregroundStyle(theme.colors.textTertiary)
                            }
                        }
                        .padding(.bottom, theme.spacing.xl)
                    }
                }
            }
        }
    }

    // MARK: - Rows

    private func featureRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.primary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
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

    private func planCard(_ plan: PlanOption) -> some View {
        let isSelected = plan == selectedPlan
        return Button {
            selectedPlan = plan
        } label: {
            HStack(spacing: theme.spacing.md) {
                // Radio indicator
                ZStack {
                    Circle()
                        .stroke(isSelected ? theme.colors.primary : theme.colors.textTertiary.opacity(0.4), lineWidth: 2)
                        .frame(width: 22, height: 22)
                    if isSelected {
                        Circle()
                            .fill(theme.colors.primary)
                            .frame(width: 12, height: 12)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(plan.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(theme.colors.textPrimary)
                        if plan.savings != nil {
                            Text(plan.savings!)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.colors.textOnPrimary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(theme.colors.primary))
                        }
                    }
                    Text(plan.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(theme.colors.textTertiary)
                }

                Spacer()

                Text(plan.priceDisplay)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
            }
            .padding(theme.spacing.md)
            .background(
                RoundedRectangle(cornerRadius: theme.radius.large)
                    .fill(theme.colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radius.large)
                            .stroke(
                                isSelected ? theme.colors.primary : Color.clear,
                                lineWidth: 2
                            )
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

enum PlanOption: Hashable {
    case annual
    case monthly

    var title: String {
        switch self {
        case .annual: "Annual"
        case .monthly: "Monthly"
        }
    }

    var subtitle: String {
        switch self {
        case .annual: "$2.50/month effective"
        case .monthly: "Cancel anytime"
        }
    }

    var priceDisplay: String {
        switch self {
        case .annual: "$29.99"
        case .monthly: "$4.99"
        }
    }

    var savings: String? {
        switch self {
        case .annual: "50% OFF"
        case .monthly: nil
        }
    }
}

#Preview {
    PaywallView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
