import SwiftUI

/// Saved conversations grouped by day, with favorites.
struct ConversationListView: View {
    @ObservedObject private var store = ConversationStore.shared
    @State private var favoritesOnly = false

    private var days: [(day: Date, items: [Conversation])] {
        let shown = store.conversations.filter { !favoritesOnly || $0.isFavorite }
        return Dictionary(grouping: shown) { Calendar.current.startOfDay(for: $0.date) }
            .map { (day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        List {
            Picker("Show", selection: $favoritesOnly) {
                Text("All").tag(false)
                Text("Favorites").tag(true)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            ForEach(days, id: \.day) { group in
                Section(group.day.formatted(date: .abbreviated, time: .omitted)) {
                    ForEach(group.items) { item in
                        NavigationLink {
                            ConversationDetailView(id: item.id)
                        } label: {
                            row(item)
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { store.delete(item.id) }
                        }
                    }
                }
            }
        }
        .overlay {
            if days.isEmpty {
                ContentUnavailableView(favoritesOnly ? "No favorites yet" : "No conversations yet",
                                       systemImage: favoritesOnly ? "star" : "text.bubble",
                                       description: Text(favoritesOnly ? "Tap the star on a conversation to keep it here."
                                                                       : "Talk with the sheep and it will show up here."))
                    .allowsHitTesting(false)
            }
        }
        .navigationTitle("Conversations")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ item: Conversation) -> some View {
        HStack(spacing: 12) {
            FavoriteButton(id: item.id, isFavorite: item.isFavorite)
                .buttonStyle(.borderless) // so the star works on its own inside the row
            VStack(alignment: .leading, spacing: 2) {
                Text(Privacy.fillName(in: item.title)).lineLimit(2)
                Text(item.date.formatted(date: .omitted, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct FavoriteButton: View {
    let id: UUID
    let isFavorite: Bool

    var body: some View {
        Button {
            ConversationStore.shared.toggleFavorite(id)
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .foregroundStyle(isFavorite ? Color.yellow : Color.secondary)
        }
        .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
    }
}

private struct ConversationDetailView: View {
    let id: UUID
    @ObservedObject private var store = ConversationStore.shared

    var body: some View {
        if let item = store.conversations.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(item.turns) { turn in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(turn.question.isEmpty ? "(question not caught)" : Privacy.fillName(in: turn.question))
                                .font(.headline)
                            if !turn.answer.isEmpty {
                                Text(verbatim: "🐑 " + Privacy.fillName(in: turn.answer))
                            }
                        }
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle(item.date.formatted(date: .abbreviated, time: .shortened))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    FavoriteButton(id: item.id, isFavorite: item.isFavorite)
                }
            }
        }
    }
}
