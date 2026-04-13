import SwiftUI

@MainActor
struct ActivityTabView: View {
    @Environment(\.theme) private var theme
    @State private var store = ActivityStore.shared
    @State private var selectedActivity: RoamActivity?

    private var activities: [RoamActivity] { store.activities }

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Custom header
                HStack {
                    Text("Walks")
                        .font(.system(size: 28, weight: .bold, design: .serif))
                        .foregroundStyle(theme.colors.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.top, theme.spacing.xs)

                if activities.isEmpty {
                    Spacer()
                    emptyState
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: theme.spacing.sm) {
                            ForEach(activities) { activity in
                                Button {
                                    selectedActivity = activity
                                } label: {
                                    ActivityRowView(activity: activity)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, theme.spacing.md)
                        .padding(.top, theme.spacing.md)
                        .padding(.bottom, 100)
                    }
                }
            }
        }
        .onAppear {
            store.loadFromDisk()
        }
        .fullScreenCover(item: $selectedActivity) { activity in
            WalkDetailView(activity: activity)
        }
    }

    private var emptyState: some View {
        VStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.1))
                    .frame(width: 80, height: 80)
                Image(systemName: "figure.walk")
                    .font(.system(size: 32))
                    .foregroundStyle(theme.colors.primary)
            }

            Text("No walks yet")
                .font(theme.fonts.headlineSmall)
                .foregroundStyle(theme.colors.textPrimary)

            Text("Start walking from the map tab.\nEcho will keep you company.")
                .font(theme.fonts.bodySmall)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.xl)
        }
        .frame(maxWidth: .infinity)
    }
}

struct ActivityRowView: View {
    @Environment(\.theme) private var theme
    let activity: RoamActivity

    var body: some View {
        HStack(spacing: theme.spacing.md) {
            ZStack {
                Circle()
                    .fill(theme.colors.primary.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: activity.activityType.iconName)
                    .font(.system(size: 18))
                    .foregroundStyle(theme.colors.primary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(activity.activityType.displayName)
                    .font(theme.fonts.bodyLarge)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(activity.startTime, style: .date)
                    .font(theme.fonts.bodySmall)
                    .foregroundStyle(theme.colors.textTertiary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(String(format: "%.1f mi", activity.distanceMiles))
                    .font(theme.fonts.labelLarge)
                    .foregroundStyle(theme.colors.textPrimary)
                Text("\(activity.tilesCleared) tiles")
                    .font(theme.fonts.bodySmall)
                    .foregroundStyle(theme.colors.textTertiary)
            }
        }
        .padding(theme.spacing.md)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
        )
    }
}

#Preview {
    ActivityTabView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
