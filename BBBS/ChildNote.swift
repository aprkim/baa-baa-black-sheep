import Foundation

/// What the family tells the sheep: its name, and a few facts so answers fit the child.
struct ChildNote: Codable, Equatable {
    struct Fact: Codable, Equatable, Identifiable {
        var id = UUID()
        var text = ""
    }

    var sheepName = ""
    var age = 4
    /// Typed as plain text, separated by commas.
    var languages = ""
    var loves = ""
    var facts: [Fact] = []
    /// Whether the live voice may use the child's name, which means sending it to OpenAI.
    /// Missing in notes saved before this existed, when the app promised never to send the name.
    var sharesChildName: Bool?

    static let maxFacts = 10
}

/// Keeps the note on this phone and saves every change right away.
@MainActor
final class ChildNoteStore: ObservableObject {
    static let shared = ChildNoteStore()
    private static let file = "child-note.json"

    @Published var note: ChildNote {
        didSet { LocalFile.save(note, to: Self.file) }
    }

    private init() {
        var saved = LocalFile.load(ChildNote.self, from: Self.file) ?? ChildNote()
        if saved.sharesChildName == nil {
            // A name typed under the old promise stays private until the parent turns this on.
            saved.sharesChildName = LocalSecrets.get(.childName).isEmpty
        }
        note = saved
        LocalFile.save(saved, to: Self.file)
    }
}

/// The part of the note that leaves the phone, with personal details taken out first.
struct OutgoingNote: Encodable {
    struct Basics: Encodable {
        let age: Int
        let languages: [String]
        let loves: [String]
    }

    let sheepName: String
    /// Left out unless the parent shares it with the live voice.
    let childName: String?
    let basics: Basics
    let facts: [String]
    let recent: [RecentItem]

    /// Only the live voice needs the real name. The text path writes {child}, filled in on the phone.
    init(_ note: ChildNote, recent: [RecentItem] = [], forLiveVoice: Bool = false) {
        let child = LocalSecrets.get(.childName)
        childName = forLiveVoice && note.sharesChildName == true && !child.isEmpty ? child : nil
        let name = note.sheepName.trimmingCharacters(in: .whitespacesAndNewlines)
        // If the sheep was given the child's own name, don't send it at all.
        sheepName = Privacy.scrub(name) == name ? name : ""
        basics = Basics(age: note.age, languages: Self.list(note.languages), loves: Self.list(note.loves))
        facts = note.facts.map { Privacy.scrub($0.text.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.isEmpty }
        self.recent = recent
    }

    private static func list(_ text: String) -> [String] {
        Privacy.scrub(text).split(whereSeparator: { ",、\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Base64 so Korean and emoji survive in a web request header.
    var headerValue: String {
        ((try? JSONEncoder().encode(self)) ?? Data()).base64EncodedString()
    }
}
