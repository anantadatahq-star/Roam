import SwiftUI

struct ContentView: View {
    @Environment(\.theme) private var theme
    @State private var selectedTab: AppTab = .map
    @State private var showOnboarding: Bool = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")

    var body: some View {
        TabView(selection: $selectedTab) {
            MapTabView()
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(AppTab.map)

            ActivityTabView()
                .tabItem {
                    Label("Walks", systemImage: "figure.walk")
                }
                .tag(AppTab.activity)

            ScoutTabView()
                .tabItem {
                    Label("Echo", systemImage: "waveform.circle.fill")
                }
                .tag(AppTab.scout)

            ProfileTabView()
                .tabItem {
                    Label("Profile", systemImage: "person.fill")
                }
                .tag(AppTab.profile)
        }
        .tint(theme.colors.primary)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView(isPresented: $showOnboarding)
        }
    }
}

enum AppTab: Hashable {
    case map
    case activity
    case scout
    case profile
}

#Preview {
    ContentView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
