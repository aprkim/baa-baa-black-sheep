import SwiftUI

/// Step 2 test screen (for the parent, not the final child UI):
/// tap, talk, see what it heard, hear it read back.
/// Transcripts are kept in memory for this run only and never saved.
struct SpeechTestView: View {
    @StateObject private var listener = SpeechListener()
    @StateObject private var speaker = Speaker()
    @State private var heard: [String] = []

    private var isListening: Bool { listener.state == .listening }

    var body: some View {
        VStack(spacing: 20) {
            Text(statusText)
                .font(.title2.weight(.semibold))
                .padding(.top, 24)

            Button(action: tap) {
                Circle()
                    .fill(isListening ? Color.red : Color.black)
                    .frame(width: 220, height: 220)
                    .overlay(
                        Text(isListening ? "Done" : "Tap")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                    )
            }
            .buttonStyle(.plain)
            .disabled(speaker.isSpeaking)
            .accessibilityLabel(isListening ? "Stop listening" : "Start listening")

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
        switch listener.state {
        case .listening: return "Listening…"
        case .idle, .problem: return "Tap and ask a question"
        }
    }

    private func tap() {
        if isListening {
            listener.finish()
            return
        }
        Task {
            await listener.start { text in
                handleHeard(text)
            }
        }
    }

    private func handleHeard(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            speaker.say("I didn't hear anything. Try again!")
            return
        }
        heard.append(trimmed)
        speaker.say("I heard: \(trimmed)")
    }
}

#Preview {
    SpeechTestView()
}
