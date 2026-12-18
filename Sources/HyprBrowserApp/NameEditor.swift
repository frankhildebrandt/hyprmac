import SwiftUI

struct NameEditor: View {
  @Bindable var scene: BrowserScene
  @FocusState private var focused: Bool

  var body: some View {
    if let entry = Binding($scene.nameEntry) {
      let renaming = entry.wrappedValue.subject == .window
      VStack(alignment: .leading, spacing: 12) {
        Text(renaming ? "Fenster benennen" : "Neuer Workspace").font(.headline)
        TextField("Name", text: entry.value)
          .textFieldStyle(.roundedBorder)
          .focused($focused)
          .onAppear { focused = true }
          .onSubmit { scene.submitName() }
        if !entry.wrappedValue.value.isEmpty, scene.proposedName == nil {
          Text("Name ungültig oder schon vergeben").font(.caption).foregroundStyle(.secondary)
        }
        HStack {
          Spacer()
          Button("Abbrechen") { scene.nameEntry = nil }
          Button(renaming ? "Speichern" : "Anlegen") { scene.submitName() }
            .buttonStyle(.borderedProminent)
            .disabled(scene.proposedName == nil)
        }
      }
      .padding(16)
      .frame(width: 320)
      .background(.thickMaterial, in: .rect(cornerRadius: 16))
      .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
      .padding(.top, 16)
    }
  }
}
