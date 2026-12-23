import HyprConfig
import HyprIPC
import SwiftUI

struct DictionaryPreferences: View {
  let setup: VoiceSetup
  @State private var resetting = false
  @State private var resetFailed = false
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
      HStack {
        Text(
          verbatim: text(
            "To rank Groq hints, HyprVoice counts shared words locally per app after insertion with any model."
          )
        )
        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Spacer()
        Button(text("Reset word counts")) { resetting = true }
          .alert(text("Reset word counts"), isPresented: $resetting) {
            Button(text("Cancel"), role: .cancel) {}
            Button(text("Reset word counts"), role: .destructive) {
              resetFailed = !setup.resetUsage()
            }
          } message: {
            Text(
              verbatim: text(
                "Clear Groq word counts for all apps? Favorites and sharing stay unchanged."))
          }
      }
      if resetFailed { warning("Couldn’t reset word counts.") }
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
