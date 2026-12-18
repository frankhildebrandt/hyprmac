import SwiftUI

struct PinEditor: View {
  @Bindable var scene: BrowserScene

  var body: some View {
    if let entry = Binding($scene.pinEntry) {
      ZStack {
        Color.black.opacity(0.19).onTapGesture { scene.pinEntry = nil }
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Label(scene.text("Edit Pinned Tab"), systemImage: entry.wrappedValue.tab.symbol).font(
              .headline)
            Spacer()
            if let owner = scene.origin(of: entry.wrappedValue.tab) {
              Text(scene.text("Profile %@", owner)).lineLimit(1).foregroundStyle(.secondary)
            }
          }
          Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
              Text(scene.text("Start Address"))
              TextField("https://…", text: entry.start).disableAutocorrection(true)
            }
            GridRow {
              Text(scene.text("Name"))
              TextField(scene.text("Use Page Title"), text: entry.name)
            }
            GridRow {
              Text(scene.text("Icon"))
              TextField(scene.text("Character or Emoji (Optional)"), text: entry.icon)
            }
          }
          .textFieldStyle(.roundedBorder)
          .onSubmit { scene.submitPin() }
          if let problem = entry.wrappedValue.problem {
            Text(problem(scene.text)).font(.callout).foregroundStyle(.secondary)
          }
          HStack {
            Spacer()
            Button(scene.text("Cancel")) { scene.pinEntry = nil }
            Button(scene.text("Save")) { scene.submitPin() }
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
