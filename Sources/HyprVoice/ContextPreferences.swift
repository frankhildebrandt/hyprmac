import HyprConfig
import SwiftUI
import UniformTypeIdentifiers

package struct ContextPreferences: View {
  let setup: VoiceSetup
  @State private var editor: ContextEditor
  @State private var choosing = false
  @State private var invalidApp = false
  private let back: () -> Void
  private var text: AppText { setup.text }

  package init(setup: VoiceSetup, editor: ContextEditor = .init(), back: @escaping () -> Void = {})
  {
    self.setup = setup
    _editor = State(initialValue: editor)
    self.back = back
  }

  package var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Button(action: back) {
          Label(text("Dictation"), systemImage: "chevron.left")
        }
        Text(verbatim: text("Field context")).font(.headline)
        Spacer()
        if !setup.contextBundles.isEmpty { existingRules }
      }
      HStack {
        TextField(
          text("App bundle ID"),
          text: Binding(get: { editor.bundle }, set: { select($0) })
        ).textFieldStyle(.roundedBorder)
        Button(text("Choose app…")) { choosing = true }
      }
      if invalidApp {
        Text(verbatim: text("Choose an app with a valid bundle ID.")).foregroundStyle(.red)
      }
      Picker(text("Field context"), selection: $editor.mode) {
        Text(verbatim: "Lua").tag(FieldContext?.none)
        ForEach([FieldContext.off, .local, .cloud], id: \.self) { mode in
          Text(verbatim: mode.title(text)).tag(Optional(mode))
        }
      }.labelsHidden().pickerStyle(.segmented)
      ContextNotice(setup: setup, mode: editor.mode, bundle: editor.bundle)
        .font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .background(.primary.opacity(0.046), in: .rect(cornerRadius: 14))
      HStack {
        if ContextRules.valid(editor.bundle) {
          let current = setup.effective.profile(for: editor.bundle).context
          Text(verbatim: text("In effect") + " · " + current.title(text))
            .font(.callout).foregroundStyle(.secondary)
        }
        Spacer()
        let mode = editor.mode ?? setup.settings.profile(for: editor.bundle).context
        Button(mode == .cloud ? text("Allow cloud for this app") : text("Save rule")) {
          editor.save(in: setup)
        }.buttonStyle(.borderedProminent).disabled(!editor.canSave || setup.contexts.invalid)
      }
    }
    .fileImporter(isPresented: $choosing, allowedContentTypes: [.applicationBundle]) { result in
      guard case .success(let url) = result else { return }
      guard let id = Bundle(url: url)?.bundleIdentifier, ContextRules.valid(id) else {
        select("")
        invalidApp = true
        return
      }
      select(id)
    }
  }

  private var existingRules: some View {
    Menu(text("App rules")) {
      ForEach(setup.contextBundles, id: \.self) { id in
        let mode = setup.effective.profile(for: id).context
        Button(id + " · " + mode.title(text)) { select(id) }
      }
    }.fixedSize()
  }

  private func select(_ bundle: String) {
    invalidApp = false
    editor.select(bundle, in: setup)
  }
}
