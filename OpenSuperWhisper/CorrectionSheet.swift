import SwiftUI

/// Lets the user correct a saved transcription and offers each changed phrase
/// as a dictionary entry. Nothing is learned without an explicit "Add".
struct CorrectionSheet: View {
    let recording: Recording
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var pending: [DictionaryEntry] = []
    @State private var saved = false

    init(recording: Recording) {
        self.recording = recording
        _text = State(initialValue: recording.transcription)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !saved {
                Text("Correct transcription")
                    .font(.headline)
                TextEditor(text: $text)
                    .font(.body)
                    .frame(minHeight: 120)
                    .padding(6)
                    .background(Color(.textBackgroundColor))
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.3), lineWidth: 1))
                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button("Save") { save() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(text == recording.transcription)
                }
            } else {
                Text("Add to dictionary?")
                    .font(.headline)
                Text("Future dictations will use the corrected spelling.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                ForEach(pending) { entry in
                    HStack {
                        Text(entry.spoken).foregroundColor(.secondary)
                        Image(systemName: "arrow.right").foregroundColor(.secondary)
                        Text(entry.written).fontWeight(.medium)
                        Spacer()
                        Button("No") { decide(entry, add: false) }
                        Button("Add") { decide(entry, add: true) }
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    private func save() {
        var updated = recording
        updated.transcription = text
        RecordingStore.shared.updateRecording(updated)
        pending = CorrectionSuggester.suggestions(
            original: recording.transcription,
            corrected: text,
            existing: AppPreferences.shared.dictionaryEntries
        )
        if pending.isEmpty {
            dismiss()
        } else {
            saved = true
        }
    }

    private func decide(_ entry: DictionaryEntry, add: Bool) {
        if add {
            AppPreferences.shared.dictionaryEntries.append(entry)
        }
        pending.removeAll { $0.id == entry.id }
        if pending.isEmpty { dismiss() }
    }
}
