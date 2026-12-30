import Foundation

/// On-device privacy helpers. Her name is swapped for {child} in saved and sent text and filled back in
/// on the phone. The one exception is the live voice, if the parent shares the name (see OutgoingNote).
enum Privacy {
    static let placeholder = "{child}"

    static func removeName(from text: String) -> String {
        let name = LocalSecrets.get(.childName)
        guard !name.isEmpty else { return text }
        // Korean attaches particles to a name ("민지는"), so whole-word matching only works for Latin letters.
        let edge = name.allSatisfy(\.isASCII) ? "\\b" : ""
        let pattern = edge + NSRegularExpression.escapedPattern(for: name) + edge
        return text.replacingOccurrences(of: pattern, with: placeholder,
                                         options: [.regularExpression, .caseInsensitive])
    }

    /// For notes a parent types: takes out her name, phone numbers, street addresses and school names.
    /// Best effort (see the limits in CLAUDE.md).
    static func scrub(_ text: String) -> String {
        let rules = [
            ("\\+?\\d[\\d\\s().-]{5,}\\d", "a phone number"),
            ("(?i)\\b\\d{1,5}\\s+(?:[a-z]+\\s+){1,3}(?:street|st|avenue|ave|road|rd|drive|dr|lane|ln|court|ct|way|boulevard|blvd)\\b", "an address"),
            ("\\b(?:[A-Z][\\w'.]*\\s+)+(?:Elementary|Preschool|Kindergarten|School|Academy)(?:\\s+School)?\\b", "a school"),
            ("[가-힣]+(?:초등학교|유치원|어린이집)", "a school"),
        ]
        let nameless = removeName(from: text).replacingOccurrences(of: placeholder, with: "the child")
        return rules.reduce(nameless) { result, rule in
            result.replacingOccurrences(of: rule.0, with: rule.1, options: .regularExpression)
        }
    }

    static func fillName(in text: String) -> String {
        let name = LocalSecrets.get(.childName)
        return text.replacingOccurrences(of: placeholder, with: name.isEmpty ? "you" : name)
    }
}
