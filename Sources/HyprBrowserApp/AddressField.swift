import SwiftUI

struct AddressField: View {
  @Bindable var scene: BrowserScene
  @FocusState private var focused: Bool

  var body: some View {
    HStack(spacing: 6) {
      if let tab = scene.selected, tab.address != "about:blank" {
        Menu {
          TabMenuItems(scene: scene, tab: tab)
        } label: {
          HStack(spacing: 3) {
            Image(systemName: tab.symbol)
            if scene.mode == .minimal, let owner = scene.origin(of: tab) {
              Text(owner).font(.caption).lineLimit(1).frame(maxWidth: 72)
            }
            Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold))
          }
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help(scene.text("Tab and Pins · %@", scene.tabTitle(tab)))
        .accessibilityLabel(scene.text("Tab and Pins · %@", scene.tabTitle(tab)))
      } else {
        Image(systemName: "globe").foregroundStyle(.secondary)
      }
      TextField(scene.text("Enter Address"), text: $scene.address)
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
        ProgressView().controlSize(.mini).accessibilityLabel(scene.text("Loading"))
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

  /// The field editor becomes first responder only after the focus change has been applied.
  private func selectAddress() {
    Task {
      await Task.yield()
      guard focused, let field = NSApp.keyWindow?.firstResponder as? NSTextView,
        field.isFieldEditor
      else { return }
      field.selectAll(nil)
    }
  }
}
