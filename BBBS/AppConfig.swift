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
}
