import AVFoundation

/// Reads text out loud with Apple's built-in voices.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isSpeaking = false

    private let synthesizer = AVSpeechSynthesizer()
    private var onDone: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Speak `text`, then call `then` when the voice has finished.
    func say(_ text: String, then: (() -> Void)? = nil) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker])
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: AppConfig.languageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        onDone = then
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    /// Stop talking right away, without calling the `then` callback.
    func stop() {
        onDone = nil
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    private func finished() {
        isSpeaking = false
        let callback = onDone
        onDone = nil
        callback?()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished() }
    }
}
