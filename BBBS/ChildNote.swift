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
        note = LocalFile.load(ChildNote.self, from: Self.file) ?? ChildNote()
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
    let basics: Basics
    let facts: [String]
    let recent: [RecentItem]

    init(_ note: ChildNote, recent: [RecentItem] = []) {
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
