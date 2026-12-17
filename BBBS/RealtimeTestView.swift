import SwiftUI

/// Test screen for live OpenAI voice. Only shown when `AppConfig.useRealtimeVoice` is true.
struct RealtimeTestView: View {
    @StateObject private var voice = RealtimeVoice()
    @State private var showSetup = false

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button {
                    voice.stop()
                    showSetup = true
                } label: {
                    Image(systemName: "gearshape").font(.title2)
                }
                .accessibilityLabel("Parent setup")
            }
            .padding(.horizontal)

            Text(statusText)
                .font(.title2.weight(.semibold))

            Button {
                if voice.isActive {
                    voice.stop()
                } else {
                    Task { await voice.start() }
                }
            } label: {
                Circle()
                    .fill(voice.isActive ? Color.red : Color.black)
                    .frame(width: 220, height: 220)
                    .overlay(
                        Text(voice.isActive ? "Stop" : "Tap")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                    )
            }
            .buttonStyle(.plain)

            if case .problem(let message) = voice.state {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            Spacer()
        }
        .sheet(isPresented: $showSetup) { ParentSetupView() }
    }

    private var statusText: String {
        switch voice.state {
        case .idle, .problem: return "Tap once, then just talk"
        case .connecting: return "Waking up…"
        case .listening: return "Listening… just talk"
        case .talking: return "Talking…"
        }
    }
}
