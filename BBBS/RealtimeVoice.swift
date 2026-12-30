import AVFoundation

/// Hands-free live voice through our Worker's relay to OpenAI Realtime.
/// Parent-speaks mode: a grown-up asks, the child listens. The child must not talk to it
/// until OpenAI approves Zero Data Retention. The open mic streams everything it hears,
/// so it only starts on a tap and closes after a short silence.
/// Audio is streamed, never written to disk. The words are saved as text on this phone.
@MainActor
final class RealtimeVoice: ObservableObject {
    enum State: Equatable {
        case idle, connecting, listening, thinking, talking
        case problem(String)
    }

    @Published private(set) var state: State = .idle

    private var socket: URLSessionWebSocketTask?
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let playFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 24_000,
                                           channels: 1, interleaved: false)!
    private let sendFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 24_000,
                                           channels: 1, interleaved: true)!
    private var quietTask: Task<Void, Never>?
    private var connectTask: Task<Void, Never>?
    /// Answer audio queued but not yet heard. The server sends audio faster than it plays.
    private var pendingBuffers = 0
    /// Bumped whenever playback is cut off, so late callbacks from old audio are ignored.
    private var playbackRound = 0
    /// After an interruption, drop leftover audio of the old answer until the next one begins.
    private var ignoreAudio = false
    private var transcript = TranscriptBuilder()

    var isActive: Bool {
        switch state {
        case .idle, .problem: return false
        default: return true
        }
    }

    func start() async {
        guard !isActive else { return }
        state = .connecting
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .problem("The microphone is off. Turn it on in Settings > Baa Baa.")
            return
        }
        guard let url = Self.realtimeURL(), !LocalSecrets.get(.appToken).isEmpty else {
            state = .problem("Set up the answer server first (gear button).")
            return
        }

        guard state == .connecting else { return } // ended while the permission prompt was up
        var request = URLRequest(url: url)
        request.setValue(LocalSecrets.get(.appToken), forHTTPHeaderField: "X-App-Token")
        request.setValue(OutgoingNote(ChildNoteStore.shared.note, forLiveVoice: true).headerValue, forHTTPHeaderField: "X-Child-Note")
        transcript = TranscriptBuilder()
        let task = URLSession.shared.webSocketTask(with: request)
        socket = task
        task.resume()
        receiveNext(on: task)

        // The microphone opens only once the server confirms the kid-safe session (`session.updated`).
        connectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled else { return }
            self?.fail("Couldn't connect. Check the internet and try again.")
        }
    }

    private func openMicrophone() {
        guard state == .connecting else { return }
        ignoreAudio = false
        connectTask?.cancel()
        connectTask = nil
        do {
            try startAudio()
        } catch {
            fail("Couldn't start the microphone: \(error.localizedDescription)")
            return
        }
        state = .listening
        endAfterQuiet()
    }

    private func fail(_ message: String) {
        stop()
        state = .problem(message)
    }

    func stop() {
        quietTask?.cancel()
        quietTask = nil
        connectTask?.cancel()
        connectTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        if player.engine != nil { // audio was set up; a failed connection never gets that far
            if engine.isRunning { engine.stop() }
            engine.inputNode.removeTap(onBus: 0)
            cutOffPlayback()
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        state = .idle
    }

    // MARK: - Audio

    private func startAudio() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker])
        try session.setActive(true)

        let input = engine.inputNode
        try input.setVoiceProcessingEnabled(true) // echo cancellation: it won't hear itself

        if player.engine == nil {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: playFormat)
        }

        let inputFormat = input.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: inputFormat, to: sendFormat) else {
            throw NSError(domain: "BBBS", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Unsupported microphone format"])
        }
        Self.installTap(on: input, format: inputFormat, converter: converter, target: sendFormat) { [weak self] base64 in
            Task { @MainActor in self?.sendAudio(base64) }
        }
        engine.prepare()
        try engine.start()
        player.play()
    }

    private func sendAudio(_ base64: String) {
        send(["type": "input_audio_buffer.append", "audio": base64])
    }

    private func play(_ pcm16: Data) {
        let frames = pcm16.count / 2
        guard frames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: playFormat, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(frames)
        pcm16.withUnsafeBytes { raw in
            for i in 0..<frames {
                let sample = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))
                channel[i] = Float(sample) / 32_768
            }
        }
        pendingBuffers += 1
        let round = playbackRound
        Self.schedule(buffer, on: player) { [weak self] in
            Task { @MainActor in self?.bufferPlayed(round: round) }
        }
    }

    private func bufferPlayed(round: Int) {
        guard round == playbackRound else { return }
        pendingBuffers -= 1
        if pendingBuffers == 0, state == .talking {
            state = .listening
            endAfterQuiet()
        }
    }

    private func cutOffPlayback() {
        playbackRound += 1
        pendingBuffers = 0
        player.stop()
    }

    // MARK: - Socket

    private func send(_ event: [String: Any]) {
        guard let socket,
              let data = try? JSONSerialization.data(withJSONObject: event),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    private func receiveNext(on task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { @MainActor in
                guard let self, self.socket === task else { return }
                switch result {
                case .failure:
                    self.fail(Self.connectionMessage(status: (task.response as? HTTPURLResponse)?.statusCode))
                case .success(let message):
                    if case .string(let text) = message { self.handle(text) }
                    self.receiveNext(on: task)
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let type = event["type"] as? String else { return }
        if let conversation = transcript.handle(type, event) {
            ConversationStore.shared.save(conversation)
        }
        switch type {
        case "session.updated":
            openMicrophone()
        case "error":
            // Mid-conversation errors are usually harmless; before the mic opens they are fatal.
            if state == .connecting {
                let code = (event["error"] as? [String: Any])?["code"] as? String
                fail("OpenAI refused the connection (\(code ?? "unknown")).")
            }
        case "response.created":
            ignoreAudio = false
        case "response.output_audio.delta":
            guard !ignoreAudio, audioStillRunning() else { return }
            if let delta = event["delta"] as? String, let audio = Data(base64Encoded: delta) {
                quietTask?.cancel() // silence is counted from the end of the answer
                state = .talking
                play(audio)
            }
        case "input_audio_buffer.speech_started":
            // Someone started talking: stop the sheep mid-sentence so they can interrupt.
            guard audioStillRunning() else { return }
            ignoreAudio = true
            cutOffPlayback()
            player.play()
            state = .listening
            quietTask?.cancel()
        case "input_audio_buffer.speech_stopped":
            state = .thinking
            endAfterQuiet()
        case "response.done":
            // Usually still playing; `bufferPlayed` switches back to listening at the real end.
            if pendingBuffers == 0, state != .listening {
                state = .listening
                endAfterQuiet()
            }
        default:
            break
        }
    }

    /// iOS stops the audio engine when headphones connect or disconnect. End cleanly instead of going deaf.
    private func audioStillRunning() -> Bool {
        if engine.isRunning { return true }
        fail("The sound output changed. Tap to start again.")
        return false
    }

    /// End the conversation when nobody has spoken for a while, so the mic never stays open.
    private func endAfterQuiet() {
        quietTask?.cancel()
        quietTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(AppConfig.realtimeQuietSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    private static func connectionMessage(status: Int?) -> String {
        switch status {
        case 401: return "The app password doesn't match the one in Cloudflare (gear button)."
        case 403: return "Live voice is off on the server, or the OpenAI key is missing in Cloudflare."
        case 404: return "The answer server address looks wrong (gear button)."
        case 429: return "The daily limit is used up. Try again tomorrow."
        case 502: return "OpenAI didn't accept the connection. Check the OpenAI key and billing."
        default: return "The connection ended."
        }
    }

    private static func realtimeURL() -> URL? {
        guard var components = URLComponents(string: LocalSecrets.get(.workerURL)),
              components.scheme == "https" else { return nil }
        components.scheme = "wss"
        let base = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        components.path = base + "/realtime"
        return components.url
    }

    // These run their closures on audio threads, so they are kept outside the main actor on purpose.

    private nonisolated static func schedule(_ buffer: AVAudioPCMBuffer,
                                             on player: AVAudioPlayerNode,
                                             played: @escaping @Sendable () -> Void) {
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in played() }
    }

    private nonisolated static func installTap(on input: AVAudioInputNode,
                                               format: AVAudioFormat,
                                               converter: AVAudioConverter,
                                               target: AVAudioFormat,
                                               send: @escaping @Sendable (String) -> Void) {
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 2_400, format: format) { buffer, _ in
            let ratio = target.sampleRate / buffer.format.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var fed = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if fed {
                    status.pointee = .noDataNow
                    return nil
                }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            guard error == nil, out.frameLength > 0, let samples = out.int16ChannelData else { return }
            let data = Data(bytes: samples[0], count: Int(out.frameLength) * 2)
            send(data.base64EncodedString())
        }
    }
}
