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
    @State private var thinking = false
    @State private var recent: [RecentItem] = []
    @State private var showSetup = false

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Spacer()
                Button {
                    endConversation()
                    showSetup = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.title2)
                }
                .accessibilityLabel("Parent setup")
            }
            .padding(.horizontal)

            Text(statusText)
                .font(.title2.weight(.semibold))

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
        .sheet(isPresented: $showSetup) {
            ParentSetupView()
        }
    }

    private var statusText: String {
        if speaker.isSpeaking { return "Talking…" }
        if thinking { return "Thinking…" }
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
        thinking = false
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

        guard LocalSecrets.isWorkerConfigured else {
            // No answer server yet: just read back what it heard.
            speaker.say("I heard: \(trimmed)") { continueOrEnd() }
            return
        }

        thinking = true
        Task {
            let question = Privacy.removeName(from: trimmed)
            let spoken: String
            do {
                let reply = try await AnswerClient.ask(question, recent: recent)
                recent.append(RecentItem(question: question, answer: reply.answer))
                if recent.count > 10 { recent.removeFirst(recent.count - 10) }
                spoken = Privacy.fillName(in: "\(reply.answer) \(reply.followUp)")
            } catch AnswerError.dailyLimit {
                spoken = "The sheep is sleepy now. Let's talk again tomorrow."
            } catch {
                spoken = "Hmm, I can't think of an answer right now. Let's ask Mom or Dad."
            }
            thinking = false
            guard inConversation else { return }
            heard.append("🐑 " + spoken)
            speaker.say(spoken) { continueOrEnd() }
        }
    }

    private func continueOrEnd() {
        if inConversation && turns < AppConfig.maxTurns {
            listen()
        } else {
            inConversation = false
        }
    }
}

#Preview {
    SpeechTestView()
}
