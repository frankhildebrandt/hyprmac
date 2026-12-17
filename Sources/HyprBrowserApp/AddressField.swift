import SwiftUI

struct AddressField: View {
  @Bindable var scene: BrowserScene
  @FocusState private var focused: Bool

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "globe").foregroundStyle(.secondary)
      TextField("Adresse eingeben", text: $scene.address)
        .textFieldStyle(.plain)
        .focused($focused)
        .disableAutocorrection(true)
        .onSubmit {
          scene.submitAddress()
          focused = false
        }
        .onAppear { focused = scene.editing }
        .onChange(of: scene.addressFocus) { _, _ in
          focused = true
          selectAddress()
        }
        .onChange(of: scene.editing) { _, editing in
          if !editing { focused = false }
        }
        .onChange(of: focused) { _, value in
          scene.editing = value
          if !value { scene.address = scene.displayedAddress }
        }
      if scene.page?.loading == true {
        ProgressView().controlSize(.mini)
      }
    }
    .padding(.horizontal, 10)
    .frame(height: 32)
    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 9))
    .overlay {
      RoundedRectangle(cornerRadius: 9).stroke(
        focused ? Color.accentColor : Color.primary.opacity(0.07), lineWidth: focused ? 2 : 1)
    }
  }

  private func selectAddress() {
    Task { @MainActor in
      await Task.yield()
      guard focused, let field = NSApp.keyWindow?.firstResponder as? NSTextView,
        field.isFieldEditor
      else { return }
      field.selectAll(nil)
    }
  }
}
