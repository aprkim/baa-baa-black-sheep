import AVFoundation
import SwiftUI

/// Live OpenAI voice, parent-speaks mode: tap once, talk back and forth, tap again to end.
/// Only shown when `AppConfig.useRealtimeVoice` is true.
struct RealtimeTestView: View {
    @StateObject private var voice = RealtimeVoice()
    @ObservedObject private var notes = ChildNoteStore.shared
    @State private var showSetup = false
    @State private var showNaming = false
    @State private var newName = ""
    @State private var glowing = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button {
                    newName = notes.note.sheepName
                    showNaming = true
                } label: {
                    Label(notes.note.sheepName.isEmpty ? "Name your sheep" : notes.note.sheepName,
                          systemImage: "pencil")
                        .font(.headline)
                        .lineLimit(1)
                }
                .disabled(voice.isActive) // a new name is used from the next conversation
                Spacer()
                Button {
                    voice.stop()
                    showSetup = true
                } label: {
                    Image(systemName: "gearshape").font(.title2)
                }
                .accessibilityLabel("For grown-ups")
            }
            .padding(.horizontal)

            Text(statusText)
                .font(.title2.weight(.semibold))

            Label(micIsLive ? "Microphone is ON" : "Microphone is off",
                  systemImage: micIsLive ? "mic.fill" : "mic.slash")
                .font(.headline)
                .foregroundStyle(micIsLive ? Palette.sun : Palette.ink.opacity(0.7))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(micIsLive ? Palette.ink : Color.clear, in: Capsule())

            Button {
                if voice.isActive {
                    voice.stop()
                } else {
                    Task { await voice.start() }
                }
            } label: {
                // Black like the sheep when resting; a glowing sun while the microphone is on.
                Circle()
                    .fill(voice.isActive ? Palette.sun : Palette.ink)
                    .frame(width: 220, height: 220)
                    .background {
                        if micIsLive { glow }
                    }
                    .overlay(
                        Text(voice.isActive ? "Stop" : "Tap")
                            .font(.largeTitle.bold())
                            .foregroundStyle(voice.isActive ? Palette.ink : .white)
                    )
            }
            .buttonStyle(.plain)
            .padding(.vertical, 16)

            if case .problem(let message) = voice.state {
                Text(message)
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .background(Palette.cream, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
            }
            Spacer()

            VStack(spacing: 6) {
                Text("Parent mode: you ask, your child listens")
                    .font(.subheadline.weight(.semibold))
                Text("While the microphone is on, everything it hears goes to OpenAI, including a child talking nearby. Please don't say last names, school or address.")
                    .font(.footnote)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            .padding(.top, 36)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background { hill }
        }
        .foregroundStyle(Palette.ink)
        .background(Palette.sky.ignoresSafeArea())
        .preferredColorScheme(.light) // the picture is a sunny day, also in dark mode
        .sheet(isPresented: $showSetup) { ParentAreaView() }
        .alert("What is your sheep's name?", isPresented: $showNaming) {
            TextField("Name", text: $newName)
            Button("Save") {
                notes.note.sheepName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            Button("Cancel", role: .cancel) {}
        }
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

    /// Soft pulse that shows the microphone is live without an alarming color.
    private var glow: some View {
        Circle()
            .fill(Palette.sun.opacity(0.45))
            .scaleEffect(glowing ? 1.2 : 1.06)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { glowing = true }
            }
            .onDisappear { glowing = false }
    }

    private var hill: some View {
        UnevenRoundedRectangle(topLeadingRadius: 48, topTrailingRadius: 48)
            .fill(Palette.grass)
            .ignoresSafeArea(edges: .bottom)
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

/// Colors taken from the daytime app icon.
private enum Palette {
    static let sky = Color(red: 150 / 255, green: 210 / 255, blue: 245 / 255)
    static let grass = Color(red: 110 / 255, green: 190 / 255, blue: 95 / 255)
    static let sun = Color(red: 255 / 255, green: 214 / 255, blue: 70 / 255)
    static let ink = Color(red: 20 / 255, green: 20 / 255, blue: 26 / 255)
    static let cream = Color(red: 255 / 255, green: 249 / 255, blue: 232 / 255)
}
