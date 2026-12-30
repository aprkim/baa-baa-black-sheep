import Foundation

/// One saved talk with the sheep. Text only; audio is never saved.
struct Conversation: Codable, Identifiable, Equatable {
    struct Turn: Codable, Identifiable, Equatable {
        var id = UUID()
        var question = ""
        var answer = ""
    }

    var id = UUID()
    var date = Date()
    var turns: [Turn] = []
    var isFavorite = false

    /// The first question names the conversation.
    var title: String {
        turns.first { !$0.question.isEmpty }?.question ?? "Conversation"
    }
}

/// Saved conversations, newest first, on this phone only.
@MainActor
final class ConversationStore: ObservableObject {
    static let shared = ConversationStore()
    private static let file = "conversations.json"

    @Published private(set) var conversations: [Conversation] {
        didSet { LocalFile.save(conversations, to: Self.file) }
    }

    private init() {
        conversations = LocalFile.load([Conversation].self, from: Self.file) ?? []
    }

    /// Adds the conversation, or updates its text if it is already saved.
    func save(_ conversation: Conversation) {
        if let index = conversations.firstIndex(where: { $0.id == conversation.id }) {
            conversations[index].turns = conversation.turns
        } else {
            conversations.insert(conversation, at: 0)
        }
    }

    func toggleFavorite(_ id: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isFavorite.toggle()
    }

    func delete(_ id: UUID) {
        conversations.removeAll { $0.id == id }
    }

    func deleteAll() {
        conversations = []
    }
}

/// Turns live voice events into question and answer text.
/// The text of a question can arrive before or after its answer, so both are matched by id.
struct TranscriptBuilder {
    private var conversation = Conversation()
    private var turnForQuestion: [String: Int] = [:]
    private var turnForAnswer: [String: Int] = [:]

    /// Returns the conversation when its text changed and is worth saving.
    mutating func handle(_ type: String, _ event: [String: Any]) -> Conversation? {
        switch type {
        case "input_audio_buffer.committed":
            guard let item = event["item_id"] as? String else { return nil }
            conversation.turns.append(.init())
            turnForQuestion[item] = conversation.turns.count - 1
            return nil
        case "response.created":
            guard let response = (event["response"] as? [String: Any])?["id"] as? String else { return nil }
            if conversation.turns.isEmpty { conversation.turns.append(.init()) }
            turnForAnswer[response] = conversation.turns.count - 1
            return nil
        case "conversation.item.input_audio_transcription.completed":
            guard let item = event["item_id"] as? String, let turn = turnForQuestion[item] else { return nil }
            conversation.turns[turn].question = Self.clean(event["transcript"])
        case "response.output_audio_transcript.done":
            guard let response = event["response_id"] as? String, let turn = turnForAnswer[response] else { return nil }
            conversation.turns[turn].answer = [conversation.turns[turn].answer, Self.clean(event["transcript"])]
                .filter { !$0.isEmpty }.joined(separator: " ")
        default:
            return nil
        }
        var saved = conversation
        saved.turns.removeAll { $0.question.isEmpty && $0.answer.isEmpty } // background noise
        return saved.turns.isEmpty ? nil : saved
    }

    private static func clean(_ text: Any?) -> String {
        Privacy.removeName(from: (text as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
