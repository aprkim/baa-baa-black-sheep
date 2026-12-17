import AVFoundation
import Speech

/// Listens through the microphone and turns speech into text with Apple's Speech framework.
/// Audio is streamed to the recognizer and never written to disk.
@MainActor
final class SpeechListener: ObservableObject {
    enum State: Equatable {
        case idle
        case listening
        case problem(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var transcript = ""
    /// True when recognition runs fully on this device (no audio sent to Apple).
    @Published private(set) var isOnDevice = false

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: AppConfig.languageCode))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var pauseTask: Task<Void, Never>?
    private var onFinish: ((String) -> Void)?

    func start(onFinish: @escaping (String) -> Void) async {
        guard state != .listening else { return }
        guard await requestPermissions() else { return }
        guard let recognizer, recognizer.isAvailable else {
            state = .problem("Speech recognition isn't available right now.")
            return
        }

        self.onFinish = onFinish
        transcript = ""

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            isOnDevice = recognizer.supportsOnDeviceRecognition
            request.requiresOnDeviceRecognition = isOnDevice
            self.request = request

            Self.installTap(on: audioEngine.inputNode, feeding: request)
            audioEngine.prepare()
            try audioEngine.start()
            state = .listening

            task = Self.makeTask(recognizer: recognizer, request: request) { [weak self] text, done in
                Task { @MainActor in
                    self?.handle(text: text, done: done)
                }
            }
            scheduleFinish(after: AppConfig.startTimeout)
        } catch {
            cleanUp()
            state = .problem("Couldn't start listening: \(error.localizedDescription)")
        }
    }

    /// Stop listening and hand back whatever was heard.
    func finish() {
        guard state == .listening else { return }
        let text = transcript
        let callback = onFinish
        cleanUp()
        state = .idle
        callback?(text)
    }

    /// Stop listening without handing anything back (used when the parent ends the conversation).
    func cancel() {
        guard state == .listening else { return }
        cleanUp()
        state = .idle
    }

    // MARK: - Private

    private func handle(text: String?, done: Bool) {
        guard state == .listening else { return }
        if let text, !text.isEmpty {
            transcript = text
            scheduleFinish(after: AppConfig.endOfSpeechPause)
        }
        if done { finish() }
    }

    private func scheduleFinish(after seconds: Double) {
        pauseTask?.cancel()
        pauseTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }

    private func cleanUp() {
        pauseTask?.cancel()
        pauseTask = nil
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        request = nil
        task?.cancel()
        task = nil
        onFinish = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func requestPermissions() async -> Bool {
        let speechAllowed = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard speechAllowed else {
            state = .problem("Speech recognition is off. Turn it on in Settings > Baa Baa.")
            return false
        }
        let micAllowed = await AVAudioApplication.requestRecordPermission()
        guard micAllowed else {
            state = .problem("The microphone is off. Turn it on in Settings > Baa Baa.")
            return false
        }
        return true
    }

    // These run their closures on audio/recognition threads, so they are kept
    // outside the main actor on purpose.

    private nonisolated static func installTap(on input: AVAudioInputNode,
                                               feeding request: SFSpeechAudioBufferRecognitionRequest) {
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    private nonisolated static func makeTask(recognizer: SFSpeechRecognizer,
                                             request: SFSpeechAudioBufferRecognitionRequest,
                                             update: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let done = (result?.isFinal ?? false) || error != nil
            update(text, done)
        }
    }
}
