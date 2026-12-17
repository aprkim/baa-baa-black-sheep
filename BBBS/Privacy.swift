import Foundation

/// On-device privacy helpers. Her name never leaves the phone:
/// it is swapped for {child} before sending and filled back in before speaking.
enum Privacy {
    static let placeholder = "{child}"

    static func removeName(from text: String) -> String {
        let name = LocalSecrets.get(.childName)
        guard !name.isEmpty else { return text }
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: name) + "\\b"
        return text.replacingOccurrences(of: pattern, with: placeholder,
                                         options: [.regularExpression, .caseInsensitive])
    }

    static func fillName(in text: String) -> String {
        let name = LocalSecrets.get(.childName)
        return text.replacingOccurrences(of: placeholder, with: name.isEmpty ? "you" : name)
    }
}
