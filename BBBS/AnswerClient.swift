import Foundation

struct AIAnswer: Decodable {
    let answer: String
    let followUp: String
    let category: String
    let topic: String?
}

struct RecentItem: Codable {
    let question: String
    let answer: String
}

enum AnswerError: Error {
    case notConfigured
    case dailyLimit
    case server(Int)
}

/// Sends her question (name already removed) to our Cloudflare Worker, which asks Claude.
enum AnswerClient {
    private struct Note: Encodable {
        let recent: [RecentItem]
    }

    private struct Body: Encodable {
        let question: String
        let note: Note
    }

    static func ask(_ question: String, recent: [RecentItem]) async throws -> AIAnswer {
        let address = LocalSecrets.get(.workerURL)
        let token = LocalSecrets.get(.appToken)
        guard !token.isEmpty, var url = URL(string: address), url.scheme == "https" else {
            throw AnswerError.notConfigured
        }
        url.append(path: "answer")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "X-App-Token")
        request.httpBody = try JSONEncoder().encode(Body(question: question, note: Note(recent: recent)))

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 429 { throw AnswerError.dailyLimit }
        guard status == 200 else { throw AnswerError.server(status) }
        return try JSONDecoder().decode(AIAnswer.self, from: data)
    }
}
