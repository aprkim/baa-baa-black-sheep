import SwiftUI

/// Everything for grown-ups, behind a multiplication question a 4-year-old can't answer.
struct ParentAreaView: View {
    @State private var unlocked = false

    var body: some View {
        if unlocked {
            ParentHomeView()
        } else {
            ParentGateView { unlocked = true }
        }
    }
}

private struct ParentGateView: View {
    let onPass: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var a = Int.random(in: 6...9)
    @State private var b = Int.random(in: 3...9)
    @State private var reply = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("For grown-ups")
                    .font(.headline)
                Text(verbatim: "\(a) × \(b) = ?")
                    .font(.largeTitle.bold())
                TextField("Answer", text: $reply)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                    .font(.title2)
                    .frame(width: 140)
                    .focused($focused)
                Spacer()
            }
            .padding(.top, 40)
            .onAppear { focused = true }
            .onChange(of: reply) { _, value in
                if Int(value) == a * b { onPass() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

private struct ParentHomeView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var notes = ChildNoteStore.shared
    @ObservedObject private var history = ConversationStore.shared
    @State private var childName = LocalSecrets.get(.childName)
    @State private var showServer = false
    @State private var confirmForget = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        ConversationListView()
                    } label: {
                        LabeledContent {
                            Text(history.conversations.count, format: .number)
                        } label: {
                            Label("Conversations", systemImage: "text.bubble")
                        }
                    }
                } footer: {
                    Text("Saved as text on this phone only. Never the audio.")
                }

                Section {
                    TextField("Name your sheep", text: $notes.note.sheepName)
                } header: {
                    Text("Sheep's name")
                } footer: {
                    Text("Let your child pick it. Don't use your child's own name.")
                }

                Section {
                    TextField("Name or nickname (optional)", text: $childName)
                        .onChange(of: childName) { _, value in LocalSecrets.set(value, for: .childName) }
                    Toggle("The sheep can say it", isOn: Binding(
                        get: { notes.note.sharesChildName ?? false },
                        set: { notes.note.sharesChildName = $0 }
                    ))
                } header: {
                    Text("Child's name")
                } footer: {
                    Text("When this is on, the name is sent to OpenAI with each conversation. A nickname works too. Turn it off or leave the name empty to send nothing.")
                }

                Section {
                    Stepper("Age: \(notes.note.age)", value: $notes.note.age, in: 2...12)
                    TextField("Languages (English, Korean)", text: $notes.note.languages)
                    TextField("Loves (dinosaurs, the moon)", text: $notes.note.loves, axis: .vertical)
                } header: {
                    Text("About your child")
                }

                Section {
                    ForEach($notes.note.facts) { $fact in
                        TextField("For example: compare sizes to animals", text: $fact.text, axis: .vertical)
                    }
                    .onDelete { notes.note.facts.remove(atOffsets: $0) }
                    if notes.note.facts.count < ChildNote.maxFacts {
                        Button {
                            notes.note.facts.append(.init())
                        } label: {
                            Label("Add something to remember", systemImage: "plus")
                        }
                    }
                } header: {
                    Text("The sheep remembers")
                } footer: {
                    Text("Saved on this phone. The sheep's name, age, languages, loves and these notes go to the AI with each conversation, so leave out full names, school, address and health. Swipe left to delete.")
                }

                Section {
                    Button("Answer server") { showServer = true }
                    Button("Forget everything") { confirmForget = true }
                }
            }
            .navigationTitle("For grown-ups")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showServer) { ParentSetupView() }
            .alert("Forget everything?", isPresented: $confirmForget) {
                Button("Forget", role: .destructive) {
                    notes.note = ChildNote(sharesChildName: true)
                    history.deleteAll()
                    childName = ""
                    LocalSecrets.set("", for: .childName)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes the sheep's name, everything about your child, and all conversations, including favorites. It can't be undone.")
            }
        }
    }
}
