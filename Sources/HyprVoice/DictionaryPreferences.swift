import HyprConfig
import HyprIPC
import SwiftUI

struct DictionaryPreferences: View {
  let setup: VoiceSetup
  @State private var query = ""
  private var text: AppText { setup.text }

  var body: some View {
    let personal = setup.dictionary.words.matchingWords(query)
    let lua = setup.settings.words.matchingWords(query)
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        TextField(text("Find a spelling, variant or app"), text: $query)
          .textFieldStyle(.roundedBorder).autocorrectionDisabled()
        Button {
          setup.wordEditor = WordDraft()
        } label: {
          Label(text("Add word"), systemImage: "plus")
        }
        .buttonStyle(.borderedProminent).disabled(setup.dictionary.invalid)
      }
      if setup.dictionary.invalid {
        warning("Check ~/.hyprvoice/dictionary.json. Editing and cloud hints are paused.")
      } else if setup.invalid {
        warning("Check the Lua file. Cloud hints are paused.")
      }
      if personal.isEmpty && lua.isEmpty {
        ContentUnavailableView {
          Label(text("No words found"), systemImage: "book.closed")
        }
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 10) {
            entries(personal, fromLua: false)
            entries(lua, fromLua: true)
          }
          .padding(.trailing, 10)
        }
      }
    }
  }

  private func warning(_ key: String) -> some View {
    Label(text(key), systemImage: "exclamationmark.triangle")
      .font(.callout).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder
  private func entries(_ words: [VoiceWord], fromLua: Bool) -> some View {
    if !words.isEmpty {
      HStack {
        Text(verbatim: text(fromLua ? "Lua entries (read-only)" : "Personal entries"))
          .font(.headline)
        Spacer()
        if fromLua && setup.configured {
          Button(text("Show Lua file"), action: setup.configure).buttonStyle(.link)
        }
      }
      ForEach(words, id: \.self) { word in
        let copy = fromLua ? setup.dictionary.entry(for: word) : nil
        HStack {
          WordDetails(word: word, text: text, compact: true, overridden: copy != nil)
          Button(text(copy != nil ? "Edit copy" : fromLua ? "Personal copy" : "Edit word")) {
            setup.wordEditor = WordDraft(editing: copy ?? word, fromLua: fromLua && copy == nil)
          }
          .disabled(setup.dictionary.invalid)
        }
        Divider()
      }
    }
  }
}
