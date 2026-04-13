import SwiftUI

struct ScoutTabView: View {
    @Environment(\.theme) private var theme
    @State private var echo = EchoService.shared
    @State private var voice = VoiceService.shared
    @State private var inputText = ""
    @FocusState private var inputFocused: Bool

    private var orbState: EchoOrbState {
        if echo.isThinking { return .thinking }
        if voice.isSpeaking { return .speaking }
        if voice.isListening { return .listening }
        return .idle
    }

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                colors: [
                    theme.colors.background,
                    theme.colors.background,
                    theme.colors.primary.opacity(0.04)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Custom header
                header
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.top, theme.spacing.xs)

                Spacer(minLength: 0)

                // Orb
                EchoOrbView(state: orbState, size: 140)
                    .frame(height: 200)

                // Status text
                statusText
                    .padding(.horizontal, theme.spacing.lg)
                    .frame(height: 44)

                // Content: last message / error / hint
                Group {
                    if let lastMsg = echo.messages.last {
                        messageBubble(lastMsg)
                    } else if let error = echo.lastError {
                        errorBanner(error)
                    } else {
                        hintText
                    }
                }
                .padding(.horizontal, theme.spacing.lg)
                .frame(minHeight: 60)

                Spacer(minLength: 0)

                // Input bar
                inputBar
                    .padding(.horizontal, theme.spacing.md)
                    .padding(.bottom, theme.spacing.xs)
            }
        }
        .animation(.smooth(duration: 0.3), value: echo.messages.count)
        .animation(.smooth(duration: 0.3), value: echo.lastError)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Echo")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(theme.colors.textPrimary)
                Text("walking with you")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.colors.textTertiary)
            }
            Spacer()
            Button { echo.reset() } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.colors.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(theme.colors.surfaceSecondary)
                    .clipShape(Circle())
            }
        }
    }

    @ViewBuilder
    private var statusText: some View {
        Group {
            if voice.isSpeaking {
                Text("Echo is talking")
                    .foregroundStyle(theme.colors.primary)
            } else if voice.isListening {
                Text(voice.currentTranscript.isEmpty ? "Listening…" : "\"\(voice.currentTranscript)\"")
                    .foregroundStyle(theme.colors.primary)
                    .lineLimit(1)
            } else if echo.isThinking {
                Text("thinking")
                    .foregroundStyle(theme.colors.textSecondary)
            } else {
                Text(" ")
            }
        }
        .font(.system(size: 15, weight: .medium))
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var hintText: some View {
        VStack(spacing: 4) {
            Text("tap the mic")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(theme.colors.textSecondary)
            Text("or type below")
                .font(.system(size: 13))
                .foregroundStyle(theme.colors.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func messageBubble(_ message: EchoMessage) -> some View {
        Text(message.content)
            .font(.system(size: 20, weight: .medium, design: .serif))
            .foregroundStyle(theme.colors.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(theme.colors.error)
                .font(.system(size: 14))
            Text(error)
                .font(.system(size: 13))
                .foregroundStyle(theme.colors.textSecondary)
                .lineLimit(3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.radius.medium)
                .fill(theme.colors.error.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: theme.radius.medium)
                        .stroke(theme.colors.error.opacity(0.3), lineWidth: 1)
                )
        )
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("type something", text: $inputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .foregroundStyle(theme.colors.textPrimary)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { sendTextMessage() }
            }
            .padding(.horizontal, theme.spacing.md)
            .padding(.vertical, 13)
            .background(theme.colors.surfaceSecondary)
            .overlay(
                Capsule()
                    .stroke(inputFocused ? theme.colors.primary.opacity(0.5) : .clear, lineWidth: 1)
            )
            .clipShape(Capsule())

            Button(action: toggleListening) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: voice.isListening
                                    ? [theme.colors.error, theme.colors.error.opacity(0.8)]
                                    : [theme.colors.primaryLight, theme.colors.primary],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                        .shadow(
                            color: (voice.isListening ? theme.colors.error : theme.colors.primary).opacity(0.5),
                            radius: 10, y: 3
                        )
                    Image(systemName: voice.isListening ? "stop.fill" : "mic.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.white)
                }
            }
        }
    }

    // MARK: - Actions

    private func sendTextMessage() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        inputText = ""
        inputFocused = false
        Task { await echo.sendMessage(text) }
    }

    private func toggleListening() {
        Task { @MainActor in
            if voice.isListening {
                echo.stopListening()
            } else {
                do {
                    try await echo.startListening()
                } catch {
                    print("[EchoTab] Listening failed: \(error)")
                }
            }
        }
    }
}

#Preview {
    ScoutTabView()
        .environment(\.theme, ThemeManager.shared)
        .preferredColorScheme(.dark)
}
