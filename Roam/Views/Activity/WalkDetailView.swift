import SwiftUI
import MapKit
import CoreLocation

struct WalkDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let activity: RoamActivity

    @State private var routePoints: [CLLocationCoordinate2D] = []

    var body: some View {
        ZStack {
            theme.colors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView {
                    VStack(spacing: theme.spacing.md) {
                        // Map preview
                        RoutePreviewMap(points: routePoints)
                            .frame(height: 260)
                            .clipShape(RoundedRectangle(cornerRadius: theme.radius.large))
                            .overlay(
                                RoundedRectangle(cornerRadius: theme.radius.large)
                                    .stroke(theme.colors.primary.opacity(0.2), lineWidth: 1)
                            )

                        // Stats grid
                        statsGrid

                        // Time card
                        timeCard
                    }
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.bottom, theme.spacing.xxl)
                }
            }
        }
        .onAppear {
            routePoints = ActivityStore.shared.routePoints(for: activity.id)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.colors.primary)
                    .frame(width: 36, height: 36)
                    .background(theme.colors.surfaceSecondary)
                    .clipShape(Circle())
            }

            Spacer()

            VStack(spacing: 0) {
                Text(activity.activityType.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
                Text(activity.startTime, style: .date)
                    .font(.system(size: 11))
                    .foregroundStyle(theme.colors.textTertiary)
            }

            Spacer()
            Color.clear.frame(width: 36, height: 36)
        }
        .padding(.horizontal, theme.spacing.md)
        .padding(.vertical, theme.spacing.md)
    }

    // MARK: - Stats

    private var statsGrid: some View {
        HStack(spacing: 8) {
            statTile(
                value: String(format: "%.1f", activity.distanceMiles),
                label: "MILES",
                color: theme.colors.primary
            )
            statTile(
                value: "\(activity.tilesCleared)",
                label: "NEW TILES",
                color: theme.colors.heatWarm
            )
            statTile(
                value: formatDuration(activity.duration),
                label: "DURATION",
                color: theme.colors.heatCool
            )
        }
    }

    private func statTile(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .serif))
                .foregroundStyle(color)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .tracking(1)
                .foregroundStyle(theme.colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.radius.large)
                        .stroke(color.opacity(0.15), lineWidth: 1)
                )
        )
    }

    private var timeCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("STARTED")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1)
                    .foregroundStyle(theme.colors.textTertiary)
                Text(activity.startTime, style: .time)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
            }
            Spacer()
            Image(systemName: "arrow.right")
                .foregroundStyle(theme.colors.primary)
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("ENDED")
                    .font(.system(size: 10, weight: .medium))
                    .tracking(1)
                    .foregroundStyle(theme.colors.textTertiary)
                Text(activity.endTime ?? activity.startTime, style: .time)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(theme.colors.textPrimary)
            }
        }
        .padding(theme.spacing.md)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.large)
                .fill(theme.colors.surface)
        )
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        if mins < 60 {
            return "\(mins)m"
        }
        let hours = mins / 60
        let remaining = mins % 60
        return "\(hours)h \(remaining)m"
    }
}

// MARK: - Route Preview Map

struct RoutePreviewMap: UIViewRepresentable {
    let points: [CLLocationCoordinate2D]

    func makeUIView(context: Context) -> MKMapView {
        let mv = MKMapView()
        mv.delegate = context.coordinator
        mv.mapType = .mutedStandard
        mv.overrideUserInterfaceStyle = .dark
        mv.pointOfInterestFilter = .excludingAll
        mv.isZoomEnabled = true
        mv.isScrollEnabled = true
        return mv
    }

    func updateUIView(_ mv: MKMapView, context: Context) {
        mv.removeOverlays(mv.overlays)

        guard !points.isEmpty else {
            let seattle = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 47.6062, longitude: -122.3321),
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            )
            mv.setRegion(seattle, animated: false)
            return
        }

        let polyline = MKPolyline(coordinates: points, count: points.count)
        mv.addOverlay(polyline)

        // Fit region to route with padding
        let rect = polyline.boundingMapRect
        let padding = UIEdgeInsets(top: 40, left: 40, bottom: 40, right: 40)
        mv.setVisibleMapRect(rect, edgePadding: padding, animated: false)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = UIColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1)
                renderer.lineWidth = 4
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

#Preview {
    WalkDetailView(activity: RoamActivity(
        id: "test",
        startTime: Date().addingTimeInterval(-1800),
        endTime: Date(),
        activityType: .walk,
        distanceMeters: 2400,
        tilesCleared: 42,
        routePoints: [],
        isActive: false
    ))
    .environment(\.theme, ThemeManager.shared)
    .preferredColorScheme(.dark)
}
