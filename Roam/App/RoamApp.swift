import SwiftUI

@main
struct RoamApp: App {
    @State private var themeManager = ThemeManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.theme, themeManager)
                .preferredColorScheme(.dark)
                .task {
                    // Kick off passive detection if enabled
                    PassiveActivityDetector.shared.start()
                }
        }
    }
}
