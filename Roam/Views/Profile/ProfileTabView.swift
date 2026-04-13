import SwiftUI

@MainActor
struct ProfileTabView: View {
    @Environment(\.theme) private var theme
    @State private var showingSettings = false
    @State private var fogStore = FogStore.shared
    @State private var retention = RetentionStore.shared
    @State private var activityStore = ActivityStore.shared

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    theme.colors.background,
                    theme.colors.background,
                    theme.colors.primary.opacity(0.03)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Custom header
                HStack {
                    Text("Profile")
                        .font(.system(size: 28, weight: .bold, design: .serif))
                        .foregroundStyle(theme.colors.textPrimary)
                    Spacer()
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(theme.colors.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(theme.colors.surfaceSecondary)
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.xs)

                ScrollView {
                    VStack(spacing: theme.spacing.md) {
                        profileHeader
                            .padding(.top, theme.spacing.sm)
                        statsGrid
                        featuredCards
                    }
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.bottom, 120)  // clears the tab bar + home indicator
                }
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    // MARK: - Header

    private var profileHeader: some View {
        VStack(spacing: 12) {
            ZStack {
                // Glow
                Circle()
                    .fill(theme.colors.primaryGlow)
                    .frame(width: 110, height: 110)
                    .blur(radius: 18)

                // Ring
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [theme.colors.primary, theme.colors.primaryDark],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 3
                    )
                    .frame(width: 84, height: 84)

                // Avatar circle
                Circle()
                    .fill(theme.colors.surface)
                    .frame(width: 78, height: 78)

                Text("V")
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(theme.colors.primary)
            }

            VStack(spacing: 2) {
                Text("Explorer")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)
                Text("Walking with Echo since today")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, theme.spacing.md)
    }

    // MARK: - Stats

    private var statsGrid: some View {
        HStack(spacing: 8) {
            statCard(
                icon: "map.fill",
                value: "\(fogStore.totalCleared)",
                label: "TILES",
                color: theme.colors.primary
            )
            statCard(
                icon: "arrow.left.and.right",
                value: String(format: "%.1f", totalMiles),
                label: "MILES",
                color: theme.colors.heatCool
            )
            statCard(
                icon: "figure.walk",
                value: "\(activityStore.activities.count)",
                label: "WALKS",
                color: theme.colors.heatMid
            )
        }
    }

    private var totalMiles: Double {
        activityStore.activities.reduce(0.0) { $0 + $1.distanceMiles }
    }

    private func statCard(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(color)
            Text(value)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(theme.colors.textPrimary)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .tracking(1)
                .foregroundStyle(theme.colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.radius.large)
                        .stroke(color.opacity(0.15), lineWidth: 1)
                )
        )
    }

    // MARK: - Featured

    private var featuredCards: some View {
        VStack(spacing: theme.spacing.sm) {
            featureCard(
                title: "ROAM RANGE",
                value: String(format: "%.1f miles", retention.roamRangeMiles),
                subtitle: "Farthest point from home",
                icon: "circle.dotted",
                gradient: [theme.colors.primary, theme.colors.primaryDark]
            )

            featureCard(
                title: "WALKING STREAK",
                value: streakDisplay,
                subtitle: streakSubtitle,
                icon: "flame.fill",
                gradient: [theme.colors.heatMid, theme.colors.primary]
            )

            milestonesCard
        }
    }

    private var streakDisplay: String {
        let n = retention.currentStreak
        if n == 0 { return "no streak yet" }
        if n == 1 { return "1 week" }
        return "\(n) weeks"
    }

    private var streakSubtitle: String {
        retention.streakPaused ? "Paused — walk this week to resume" : "Consistency over intensity"
    }

    private func featureCard(title: String, value: String, subtitle: String, icon: String, gradient: [Color]) -> some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: gradient.map { $0.opacity(0.25) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 48, height: 48)
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundStyle(
                        LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(theme.colors.textTertiary)
                Text(value)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textSecondary)
            }

            Spacer()
        }
        .padding(theme.spacing.md)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
        )
    }

    private var milestonesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.colors.milestoneGold)
                Text("MILESTONES")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(theme.colors.textTertiary)
                Spacer()
                Text("\(retention.achievedMilestones.count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.colors.primary)
            }
            if retention.achievedMilestones.isEmpty {
                Text("Complete neighborhoods to earn them")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.colors.textSecondary)
            } else {
                // Show latest 3 milestones
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(retention.achievedMilestones.sorted().prefix(3)), id: \.self) { key in
                        Text(formatMilestone(key))
                            .font(.system(size: 13))
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(theme.spacing.md)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
        )
    }

    private func formatMilestone(_ key: String) -> String {
        // key is "Neighborhood-25" or similar
        let parts = key.split(separator: "-")
        guard parts.count == 2 else { return key }
        return "\(parts[0]) — \(parts[1])%"
    }
}

#Preview {
    ProfileTabView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
