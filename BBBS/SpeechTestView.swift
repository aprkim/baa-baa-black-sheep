import SwiftUI

/// Test screen (for the parent, not the final child UI).
/// Tap once to start a hands-free conversation: she talks, it reads back what it heard,
/// then listens again on its own. It stops when she goes quiet, after a few turns,
/// or when you tap Stop. Transcripts are kept in memory for this run only and never saved.
struct SpeechTestView: View {
    @StateObject private var listener = SpeechListener()
    @StateObject private var speaker = Speaker()
    @State private var heard: [String] = []
    @State private var inConversation = false
    @State private var turns = 0

    var body: some View {
        VStack(spacing: 20) {
            Text(statusText)
                .font(.title2.weight(.semibold))
                .padding(.top, 24)

            Button(action: tap) {
                Circle()
                    .fill(inConversation ? Color.red : Color.black)
                    .frame(width: 220, height: 220)
                    .overlay(
                        Text(inConversation ? "Stop" : "Tap")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(inConversation ? "Stop talking" : "Start talking")

            Text(listener.transcript.isEmpty ? " " : listener.transcript)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if case .problem(let message) = listener.state {
                Text(message)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Text(listener.isOnDevice ? "Recognition: on this device" : "Recognition: may use Apple's servers")
                .font(.footnote)
                .foregroundStyle(.secondary)

            List {
                Section("Heard this time (not saved)") {
                    ForEach(Array(heard.enumerated().reversed()), id: \.offset) { item in
                        Text(item.element)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    private var statusText: String {
        if speaker.isSpeaking { return "Talking…" }
        if listener.state == .listening { return "Listening… just talk" }
        return inConversation ? "One moment…" : "Tap once, then just talk"
    }

    private func tap() {
        if inConversation {
            endConversation()
        } else {
            inConversation = true
            turns = 0
            listen()
        }
    }

    private func listen() {
        Task {
            await listener.start { text in
                handleHeard(text)
            }
            if case .problem = listener.state {
                inConversation = false
            }
        }
    }

    private func endConversation() {
        inConversation = false
        listener.cancel()
        speaker.stop()
    }

    private func handleHeard(_ text: String) {
        guard inConversation else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            // She went quiet: end the conversation instead of nudging her to keep talking.
            inConversation = false
            return
        }
        heard.append(trimmed)
        turns += 1
        speaker.say("I heard: \(trimmed)") {
            if inConversation && turns < AppConfig.maxTurns {
                listen()
            } else {
                inConversation = false
            }
        }
    }
}

#Preview {
    SpeechTestView()
}
