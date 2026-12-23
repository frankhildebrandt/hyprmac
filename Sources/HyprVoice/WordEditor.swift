import HyprConfig
import SwiftUI

struct WordEditor: View {
  let setup: VoiceSetup
  @State var draft: WordDraft
  @State private var failed = false
  @State private var removing = false
  @Environment(\.dismiss) private var dismiss
  private var text: AppText { setup.text }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(verbatim: text(draft.original == nil ? "Add word" : "Edit word")).font(.title2.bold())
      VStack(alignment: .leading, spacing: 5) {
        Text(verbatim: text("Preferred spelling")).fontWeight(.medium)
        TextField("HyprVoice", text: $draft.spelling)
      }
      VStack(alignment: .leading, spacing: 5) {
        Text(verbatim: text("Variants (one per line)")).fontWeight(.medium)
        TextEditor(text: $draft.variants)
          .font(.body).padding(5).frame(height: 76)
          .background(.background, in: .rect(cornerRadius: 6))
          .overlay(.quaternary, in: .rect(cornerRadius: 6).stroke())
      }
      VStack(alignment: .leading, spacing: 6) {
        Picker(selection: $draft.allApps) {
          Text(verbatim: text("All apps")).tag(true)
          Text(verbatim: text("One app")).tag(false)
        } label: {
          Text(verbatim: text("App bundle ID"))
        }.pickerStyle(.segmented).labelsHidden()
        if !draft.allApps {
          LabeledContent(text("App bundle ID")) {
            TextField("com.example.editor", text: $draft.bundle)
          }
        }
      }
      Toggle(text("Favorite for Groq"), isOn: $draft.favorite).toggleStyle(.checkbox)
      WordSharing(text: text, enabled: $draft.cloud)
      if draft.original != nil {
        Text(verbatim: text("Changing this entry can restore earlier sharing rules."))
          .font(.callout).foregroundStyle(.secondary)
      }
      if failed || setup.dictionary.invalid {
        Text(verbatim: text("Couldn’t save. Check the file and conflicting entries."))
          .foregroundStyle(.red)
      }
      actions
    }
    .textFieldStyle(.roundedBorder).autocorrectionDisabled().writingToolsBehavior(.disabled)
    .padding(22).frame(width: 460)
  }

  private var actions: some View {
    HStack {
      if let original = draft.original {
        Button(text("Remove word"), role: .destructive) { removing = true }
          .disabled(setup.dictionary.invalid)
          .alert(text("Remove word"), isPresented: $removing) {
            Button(text("Cancel"), role: .cancel) {}
            Button(text("Remove"), role: .destructive) {
              update { try setup.dictionary.remove(original) }
            }
          } message: {
            Text(
              verbatim: original.spelling + "\n"
                + text("Changing this entry can restore earlier sharing rules."))
          }
      }
      Spacer()
      Button(text("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
      Button(text("Save")) {
        guard let word = draft.word else { return }
        update { try setup.dictionary.save(word, replacing: draft.original) }
      }
      .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
      .disabled(draft.word == nil || setup.dictionary.invalid)
    }
  }

  private func update(_ save: () throws -> Void) {
    do {
      try save()
      dismiss()
    } catch { failed = true }
  }
}
