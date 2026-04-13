import SwiftUI
import MapKit
import CoreLocation

struct MapTabView: View {
    @Environment(\.theme) private var theme
    @State private var centerCoordinate = CLLocationCoordinate2D(latitude: 47.6062, longitude: -122.3321)
    @State private var showingCoverage = false
    @State private var locationManager = LocationManager.shared
    @State private var fogStore = FogStore.shared
    @State private var neighborhoodService = NeighborhoodService.shared
    @State private var isTracking = false

    var body: some View {
        ZStack {
            // Full-bleed map
            FogMapView(
                centerCoordinate: $centerCoordinate,
                fogStore: fogStore,
                showsUserLocation: true
            )
            .ignoresSafeArea()
            .onReceive(NotificationCenter.default.publisher(for: .locationDidUpdate)) { n in
                handleLocationUpdate(n)
            }

            // Top chip
            VStack {
                topStatusChip
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.top, theme.spacing.xs)
                Spacer()
            }

            // Bottom controls
            VStack {
                Spacer()
                bottomControls
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.bottom, theme.spacing.sm)
            }
        }
        .onAppear {
            locationManager.requestPermission()
        }
        .onReceive(NotificationCenter.default.publisher(for: .passiveWalkDidStart)) { _ in
            isTracking = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .passiveWalkDidStop)) { _ in
            isTracking = false
        }
    }

    // MARK: - Top chip

    private var topStatusChip: some View {
        HStack(spacing: theme.spacing.md) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Roam")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)
                Text((neighborhoodService.currentNeighborhood ?? "SEATTLE").uppercased())
                    .font(.system(size: 9, weight: .medium))
                    .tracking(1.5)
                    .foregroundStyle(theme.colors.textTertiary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.primary)
                Text("\(fogStore.totalCleared)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                Text("tiles")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.colors.textTertiary)
            }
        }
        .padding(.horizontal, theme.spacing.md + 2)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(theme.colors.surface.opacity(0.92))
                .overlay(
                    Capsule().stroke(theme.colors.primary.opacity(0.2), lineWidth: 1)
                )
        )
    }

    // MARK: - Bottom controls

    private var bottomControls: some View {
        HStack(spacing: theme.spacing.sm) {
            // Coverage button
            iconButton(system: "chart.bar.fill", color: theme.colors.textPrimary) {
                showingCoverage.toggle()
            }

            // Start/Stop walking — hero
            Button {
                toggleTracking()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isTracking ? "stop.fill" : "figure.walk")
                        .font(.system(size: 16, weight: .bold))
                    Text(isTracking ? "Stop" : "Start walking")
                        .font(.system(size: 15, weight: .semibold))
                        .fixedSize()
                }
                .foregroundStyle(Color.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: isTracking
                                    ? [theme.colors.error, theme.colors.error.opacity(0.85)]
                                    : [theme.colors.primaryLight, theme.colors.primary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .shadow(
                    color: (isTracking ? theme.colors.error : theme.colors.primary).opacity(0.5),
                    radius: 12,
                    y: 4
                )
            }
            .layoutPriority(1)

            // Center on user
            iconButton(system: "location.fill", color: theme.colors.primary) {
                if let loc = locationManager.currentLocation {
                    centerCoordinate = loc.coordinate
                }
            }
        }
        .sheet(isPresented: $showingCoverage) {
            CoverageSheetView()
        }
    }

    private func iconButton(system: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 52, height: 52)
                .background(
                    Circle()
                        .fill(theme.colors.surface.opacity(0.92))
                        .overlay(
                            Circle().stroke(theme.colors.primary.opacity(0.2), lineWidth: 1)
                        )
                )
                .shadow(color: .black.opacity(0.4), radius: 8, y: 3)
        }
    }

    // MARK: - Actions

    private func toggleTracking() {
        Task { @MainActor in
            if isTracking {
                locationManager.stopTracking()
                EchoProactive.shared.stopSession()
                ActivityStore.shared.stopWalk()
                PassiveActivityDetector.shared.manualSessionStopped()
                isTracking = false
            } else {
                locationManager.startTracking()
                EchoProactive.shared.startSession()
                ActivityStore.shared.startWalk()
                PassiveActivityDetector.shared.manualSessionStarted()
                isTracking = true
            }
        }
    }

    private func handleLocationUpdate(_ notification: Notification) {
        guard let location = notification.userInfo?["location"] as? CLLocation else { return }
        fogStore.clearFog(at: location.coordinate)
    }
}

// MARK: - Coverage Sheet

struct CoverageSheetView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var fogStore = FogStore.shared
    @State private var coverage: [(name: String, tiles: Int)] = []

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("Your Map")
                        .font(.system(size: 22, weight: .bold, design: .serif))
                        .foregroundStyle(theme.colors.textPrimary)
                    Spacer()
                    Button("Done") { dismiss() }
                        .foregroundStyle(theme.colors.primary)
                        .font(.system(size: 17, weight: .semibold))
                }
                .padding(.horizontal, theme.spacing.md)
                .padding(.vertical, theme.spacing.md)

                ScrollView {
                    VStack(spacing: theme.spacing.md) {
                        // Hero stat
                        VStack(spacing: theme.spacing.xs) {
                            Text("SEATTLE")
                                .font(.system(size: 11, weight: .medium))
                                .tracking(1.5)
                                .foregroundStyle(theme.colors.textTertiary)
                            Text("\(fogStore.totalCleared)")
                                .font(.system(size: 56, weight: .bold, design: .serif))
                                .foregroundStyle(theme.colors.primary)
                            Text("tiles cleared")
                                .font(theme.fonts.bodyMedium)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, theme.spacing.xl)
                        .background(
                            RoundedRectangle(cornerRadius: theme.radius.large)
                                .fill(theme.colors.surface)
                        )

                        // Neighborhoods list
                        if !coverage.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("NEIGHBORHOODS")
                                    .font(.system(size: 10, weight: .medium))
                                    .tracking(1.2)
                                    .foregroundStyle(theme.colors.textTertiary)
                                    .padding(.leading, 4)
                                    .padding(.top, 4)

                                VStack(spacing: 0) {
                                    ForEach(coverage.prefix(15), id: \.name) { item in
                                        HStack {
                                            Text(item.name)
                                                .font(.system(size: 15, weight: .medium))
                                                .foregroundStyle(theme.colors.textPrimary)
                                            Spacer()
                                            Text("\(item.tiles)")
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(theme.colors.primary)
                                        }
                                        .padding(.horizontal, theme.spacing.md)
                                        .padding(.vertical, 12)
                                        if item.name != coverage.prefix(15).last?.name {
                                            Divider()
                                                .overlay(theme.colors.surfaceSecondary)
                                        }
                                    }
                                }
                                .background(
                                    RoundedRectangle(cornerRadius: theme.radius.large)
                                        .fill(theme.colors.surface)
                                )
                            }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "map")
                                    .font(.system(size: 28))
                                    .foregroundStyle(theme.colors.textTertiary)
                                Text("Take a walk to start your map")
                                    .font(theme.fonts.bodyMedium)
                                    .foregroundStyle(theme.colors.textSecondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, theme.spacing.xl)
                            .background(
                                RoundedRectangle(cornerRadius: theme.radius.large)
                                    .fill(theme.colors.surface)
                            )
                        }

                        // Reset
                        Button(role: .destructive) {
                            fogStore.resetFog()
                            coverage = []
                        } label: {
                            Text("Reset all fog")
                                .font(theme.fonts.labelLarge)
                                .foregroundStyle(theme.colors.error)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, theme.spacing.md)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.radius.medium)
                                        .fill(theme.colors.error.opacity(0.1))
                                )
                        }
                    }
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.bottom, theme.spacing.xxl)
                }
            }
        }
        .onAppear {
            coverage = NeighborhoodService.shared.coverageByNeighborhood()
        }
    }
}

#Preview {
    MapTabView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
