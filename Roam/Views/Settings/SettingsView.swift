import SwiftUI

@MainActor
struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var selectedFont = "System"
    @State private var selectedChattiness: Chattiness = .normal
    @State private var fogOpacity: Double = 0.92
    @State private var voiceEnabled = true
    @State private var passiveEnabled = true
    @State private var dailyReminder = true
    @State private var streakSaver = true
    @State private var dailyReminderHour = 10
    @State private var apiKey: String = ""
    @State private var showingAPIKeyAlert = false
    @State private var showingPaywall = false
    @State private var showingGroups = false
    @State private var groupStore = GroupStore.shared

    private let availableFonts = [
        "System",
        "Avenir Next",
        "Futura",
        "Gill Sans",
        "Helvetica Neue",
        "New York",
        "Times New Roman"
    ]

    var body: some View {
        NavigationStack {
            List {
                // Appearance
                Section("Appearance") {
                    Picker("Font", selection: $selectedFont) {
                        ForEach(availableFonts, id: \.self) { font in
                            Text(font)
                                .font(font == "System" ? .body : .custom(font, size: 17))
                                .tag(font)
                        }
                    }
                    .onChange(of: selectedFont) {
                        theme.applyFontFamily(selectedFont)
                    }

                    VStack(alignment: .leading, spacing: theme.spacing.xs) {
                        Text("Fog Opacity")
                        Slider(value: $fogOpacity, in: 0.6...1.0, step: 0.05)
                            .tint(theme.colors.primary)
                        Text("\(Int(fogOpacity * 100))%")
                            .font(theme.fonts.caption)
                            .foregroundStyle(theme.colors.textTertiary)
                    }
                }

                // Walking
                Section {
                    Toggle("Auto-detect walks", isOn: $passiveEnabled)
                        .tint(theme.colors.primary)
                        .onChange(of: passiveEnabled) { _, new in
                            PassiveActivityDetector.shared.isEnabled = new
                        }
                } header: {
                    Text("Walking")
                } footer: {
                    Text("When on, Roam quietly watches for walking and starts a session on its own. You can always tap Start walking manually.")
                        .font(.system(size: 11))
                }

                // Echo
                Section("Echo") {
                    Toggle("Voice enabled", isOn: $voiceEnabled)
                        .tint(theme.colors.primary)
                        .onChange(of: voiceEnabled) { _, new in
                            UserDefaults.standard.set(new, forKey: "voiceEnabled")
                        }

                    Picker("How often Echo talks", selection: $selectedChattiness) {
                        ForEach(Chattiness.allCases, id: \.self) { c in
                            Text(c.displayName).tag(c)
                        }
                    }
                    .onChange(of: selectedChattiness) { _, new in
                        UserDefaults.standard.set(new.rawValue, forKey: "echoChattiness")
                    }

                    Button {
                        showingAPIKeyAlert = true
                    } label: {
                        HStack {
                            Text("OpenRouter API Key")
                            Spacer()
                            Text(apiKey.isEmpty ? "Not set" : "•••• set")
                                .foregroundStyle(theme.colors.textTertiary)
                        }
                    }
                }

                // Notifications
                Section {
                    Toggle("Daily reminder", isOn: $dailyReminder)
                        .tint(theme.colors.primary)
                        .onChange(of: dailyReminder) { _, new in
                            NotificationService.shared.dailyReminderEnabled = new
                        }

                    if dailyReminder {
                        Picker("Time", selection: $dailyReminderHour) {
                            ForEach(6..<22) { h in
                                Text(formatHour(h)).tag(h)
                            }
                        }
                        .onChange(of: dailyReminderHour) { _, new in
                            NotificationService.shared.dailyReminderHour = new
                        }
                    }

                    Toggle("Streak saver", isOn: $streakSaver)
                        .tint(theme.colors.primary)
                        .onChange(of: streakSaver) { _, new in
                            NotificationService.shared.streakSaverEnabled = new
                        }
                } header: {
                    Text("Echo reminders")
                } footer: {
                    Text("Gentle nudges in Echo's voice. Never spam.")
                        .font(.system(size: 11))
                }

                // Premium
                Section("Roam+") {
                    HStack {
                        Text("Plan")
                        Spacer()
                        Text("Free")
                            .foregroundStyle(theme.colors.textSecondary)
                    }

                    Button {
                        showingPaywall = true
                    } label: {
                        HStack {
                            Text("Upgrade to Roam+")
                                .font(theme.fonts.labelLarge)
                            Spacer()
                            Text("$29.99/yr")
                                .font(theme.fonts.labelMedium)
                        }
                        .foregroundStyle(theme.colors.textOnPrimary)
                        .padding(theme.spacing.md)
                        .background(theme.colors.primary)
                        .clipShape(RoundedRectangle(cornerRadius: theme.radius.medium))
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                // Social
                Section("Social") {
                    Button {
                        showingGroups = true
                    } label: {
                        HStack {
                            Image(systemName: "person.2.fill")
                                .foregroundStyle(theme.colors.primary)
                            Text("Groups")
                                .foregroundStyle(theme.colors.textPrimary)
                            Spacer()
                            Text("\(groupStore.groups.count)")
                                .foregroundStyle(theme.colors.textTertiary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.colors.textTertiary)
                        }
                    }
                }

                // Account
                Section("Account") {
                    Button("Sign In with Apple") {
                        // TODO: Auth
                    }
                }

                // About
                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(theme.colors.textTertiary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $showingPaywall) {
                PaywallView()
            }
            .fullScreenCover(isPresented: $showingGroups) {
                GroupsView()
            }
            .alert("OpenRouter API Key", isPresented: $showingAPIKeyAlert) {
                TextField("sk-or-v1-...", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Save") {
                    saveAPIKey()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Needed for Echo to talk. Find yours at openrouter.ai")
            }
            .onAppear {
                apiKey = UserDefaults.standard.string(forKey: "OPENROUTER_API_KEY") ?? ""
                passiveEnabled = PassiveActivityDetector.shared.isEnabled
                voiceEnabled = UserDefaults.standard.object(forKey: "voiceEnabled") as? Bool ?? true
                if let raw = UserDefaults.standard.string(forKey: "echoChattiness"),
                   let c = Chattiness(rawValue: raw) {
                    selectedChattiness = c
                }
                dailyReminder = NotificationService.shared.dailyReminderEnabled
                streakSaver = NotificationService.shared.streakSaverEnabled
                dailyReminderHour = NotificationService.shared.dailyReminderHour
            }
        }
    }

    private func formatHour(_ hour: Int) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "h a"
        var comps = DateComponents()
        comps.hour = hour
        let date = Calendar.current.date(from: comps) ?? Date()
        return fmt.string(from: date).lowercased()
    }

    private func saveAPIKey() {
        UserDefaults.standard.set(apiKey, forKey: "OPENROUTER_API_KEY")
        Task {
            await OpenRouterClient.shared.setAPIKey(apiKey)
        }
    }
}

#Preview {
    SettingsView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
