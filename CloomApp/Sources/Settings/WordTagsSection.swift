import SwiftUI

/// An editable list of words, shown as tags instead of one row each.
struct WordTagsSection: View {
    let title: String
    let prompt: String
    let key: String
    let defaults: () -> [String]

    @State private var words: [String] = []
    @State private var newWord = ""

    var body: some View {
        Section {
            FlowLayout(spacing: 6) {
                ForEach(words, id: \.self, content: tag)
            }
            HStack {
                TextField(prompt, text: $newWord, prompt: Text(prompt))
                    .labelsHidden()
                    .onSubmit(add)
                Button("Add", action: add)
                    .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } header: {
            HStack {
                Text(title)
                Spacer()
                Button("Reset to Defaults") { save(defaults()) }.font(.caption)
            }
        }
        .onAppear { words = UserDefaults.standard.stringArray(forKey: key) ?? defaults() }
    }

    private func tag(_ word: String) -> some View {
        HStack(spacing: 2) {
            Text(word)
            Button {
                save(words.filter { $0 != word })
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Remove “\(word)”")
            .accessibilityLabel("Remove \(word)")
        }
        .padding(.leading, 10)
        .background(.quaternary, in: Capsule())
    }

    private func add() {
        let word = newWord.trimmingCharacters(in: .whitespaces).lowercased()
        guard !word.isEmpty else { return }
        if !words.contains(word) { save((words + [word]).sorted()) }
        newWord = ""
    }

    private func save(_ list: [String]) {
        words = list
        UserDefaults.standard.set(list, forKey: key)
    }
}
