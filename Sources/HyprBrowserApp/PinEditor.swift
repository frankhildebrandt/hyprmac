import SwiftUI

struct PinEditor: View {
  @Bindable var scene: BrowserScene

  var body: some View {
    if let entry = Binding($scene.pinEntry) {
      ZStack {
        Color.black.opacity(0.19).onTapGesture { scene.pinEntry = nil }
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Label("Pin bearbeiten", systemImage: entry.wrappedValue.tab.symbol).font(.headline)
            Spacer()
            if let owner = scene.origin(of: entry.wrappedValue.tab) {
              Text("Profil \(owner)").lineLimit(1).foregroundStyle(.secondary)
            }
          }
          Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
              Text("Startadresse")
              TextField("https://…", text: entry.start).disableAutocorrection(true)
            }
            GridRow {
              Text("Name")
              TextField("Seitentitel verwenden", text: entry.name)
            }
            GridRow {
              Text("Icon")
              TextField("Zeichen oder Emoji (optional)", text: entry.icon)
            }
          }
          .textFieldStyle(.roundedBorder)
          .onSubmit { scene.submitPin() }
          if let problem = entry.wrappedValue.problem {
            Text(problem).font(.callout).foregroundStyle(.secondary)
          }
          HStack {
            Spacer()
            Button("Abbrechen") { scene.pinEntry = nil }
            Button("Speichern") { scene.submitPin() }
              .buttonStyle(.borderedProminent)
              .disabled(entry.wrappedValue.problem != nil)
          }
        }
        .padding(18)
        .frame(maxWidth: 420)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .padding(16)
      }
    }
  }
}
