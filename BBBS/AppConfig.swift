import Foundation

enum AppConfig {
    /// The one place to change the app's language (speech recognition and voice).
    static let languageCode = "en-US"

    /// How long to wait after she stops talking before we treat the question as finished.
    /// Young children pause a lot mid-sentence, so this is generous.
    static let endOfSpeechPause: Double = 2.0

    /// How long to wait for her to start talking before giving up.
    static let startTimeout: Double = 8.0

    /// Hands-free conversation ends after this many turns, so it never keeps her chatting.
    static let maxTurns = 6

    /// April's Cloudflare Worker. Used unless another address is saved in Parent setup.
    /// Not a secret: the Worker rejects anyone without the app password.
    static let defaultWorkerURL = "https://bbbs-worker.aprkim.workers.dev"

    /// Live OpenAI voice, parent-speaks mode only: a grown-up asks, the child listens.
    /// The child must not talk to it until OpenAI approves Zero Data Retention.
    static let useRealtimeVoice = true

    /// Live voice closes the microphone after this many seconds with nobody talking.
    static let realtimeQuietSeconds: Double = 15
}
