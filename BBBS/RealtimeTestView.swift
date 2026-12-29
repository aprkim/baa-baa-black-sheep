import AVFoundation
import SwiftUI

/// Live OpenAI voice, parent-speaks mode: tap once, talk back and forth, tap again to end.
/// Only shown when `AppConfig.useRealtimeVoice` is true.
struct RealtimeTestView: View {
    @StateObject private var voice = RealtimeVoice()
    @State private var showSetup = false
    @Environment(\.scenePhase) private var scenePhase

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

            Label(micIsLive ? "Microphone is ON" : "Microphone is off",
                  systemImage: micIsLive ? "mic.fill" : "mic.slash")
                .font(.headline)
                .foregroundStyle(micIsLive ? .white : .secondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(micIsLive ? Color.red : Color.clear, in: Capsule())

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

            VStack(spacing: 6) {
                Text("Parent mode: you ask, your child listens")
                    .font(.subheadline.weight(.semibold))
                Text("While the microphone is on, everything it hears goes to OpenAI, including a child talking nearby. Please don't say names, school or address.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
        .sheet(isPresented: $showSetup) { ParentSetupView() }
        .onChange(of: scenePhase) { _, phase in
            // Never keep listening once the app is off the screen.
            if phase == .background { voice.stop() }
        }
        .onChange(of: voice.isActive) { _, active in
            // Don't let the screen lock in the middle of an answer.
            UIApplication.shared.isIdleTimerDisabled = active
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)
            .receive(on: RunLoop.main)) { _ in
            // A phone call or Siri took the microphone.
            if voice.isActive { voice.stop() }
        }
    }

    private var micIsLive: Bool {
        voice.isActive && voice.state != .connecting
    }

    private var statusText: String {
        switch voice.state {
        case .idle, .problem: return "Tap once, then just talk"
        case .connecting: return "Waking up…"
        case .listening: return "Listening… just talk, tap to end"
        case .thinking: return "Thinking…"
        case .talking: return "Talking… you can interrupt"
        }
    }
}
