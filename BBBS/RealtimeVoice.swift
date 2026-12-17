import AVFoundation

/// Hands-free live voice through our Worker's relay to OpenAI Realtime.
/// OFF unless `AppConfig.useRealtimeVoice` is true (only after OpenAI approves
/// Zero Data Retention). Audio is streamed, never written to disk.
@MainActor
final class RealtimeVoice: ObservableObject {
    enum State: Equatable {
        case idle, connecting, listening, talking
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

    var isActive: Bool {
        switch state {
        case .idle, .problem: return false
        default: return true
        }
    }

    func start() async {
        guard !isActive else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .problem("The microphone is off. Turn it on in Settings > Baa Baa.")
            return
        }
        guard let url = Self.realtimeURL(), !LocalSecrets.get(.appToken).isEmpty else {
            state = .problem("Set up the answer server first (gear button).")
            return
        }

        state = .connecting
        var request = URLRequest(url: url)
        request.setValue(LocalSecrets.get(.appToken), forHTTPHeaderField: "X-App-Token")
        let task = URLSession.shared.webSocketTask(with: request)
        socket = task
        task.resume()
        receiveNext()

        do {
            try startAudio()
        } catch {
            stop()
            state = .problem("Couldn't start the microphone: \(error.localizedDescription)")
            return
        }
        state = .listening
        endAfterQuiet()
    }

    func stop() {
        quietTask?.cancel()
        quietTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        player.stop()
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
        player.scheduleBuffer(buffer, completionHandler: nil)
    }

    // MARK: - Socket

    private func send(_ event: [String: Any]) {
        guard let socket,
              let data = try? JSONSerialization.data(withJSONObject: event),
              let text = String(data: data, encoding: .utf8) else { return }
        socket.send(.string(text)) { _ in }
    }

    private func receiveNext() {
        socket?.receive { [weak self] result in
            Task { @MainActor in
                guard let self, self.socket != nil else { return }
                switch result {
                case .failure:
                    self.stop()
                    self.state = .problem("The connection ended.")
                case .success(let message):
                    if case .string(let text) = message { self.handle(text) }
                    self.receiveNext()
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let type = event["type"] as? String else { return }
        switch type {
        case "response.output_audio.delta":
            if let delta = event["delta"] as? String, let audio = Data(base64Encoded: delta) {
                play(audio)
                state = .talking
                endAfterQuiet()
            }
        case "input_audio_buffer.speech_started":
            // She started talking: stop the sheep mid-sentence so she can interrupt.
            player.stop()
            player.play()
            state = .listening
            endAfterQuiet()
        case "response.done":
            state = .listening
            endAfterQuiet()
        default:
            break
        }
    }

    /// End the conversation when nobody has spoken for a while, instead of nudging her to keep chatting.
    private func endAfterQuiet() {
        quietTask?.cancel()
        quietTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(AppConfig.realtimeQuietSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.stop()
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
