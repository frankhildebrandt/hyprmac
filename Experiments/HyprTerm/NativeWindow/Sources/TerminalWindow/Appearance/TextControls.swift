import HyprIPC
import SwiftUI

extension AppearanceSettings {
  @ViewBuilder var colorControls: some View {
    color("Text color", key: .foreground, rgb: look.foregroundColor)
    Divider()
    color("Background color", key: .background, rgb: look.backgroundColor)
    Divider()
    color("Cursor color", key: .cursor, rgb: look.cursorColor ?? look.foregroundColor)
  }

  private func color(_ title: String, key: TerminalViewCommand.Key, rgb: UInt32) -> some View {
    let label = settings.text(title)
    let binding = Binding<Color>(
      get: { Color(nsColor: NSColor(terminalRGB: rgb)) },
      set: { if let hex = NSColor($0).terminalHex { perform(.set(key, hex)) } })
    return LabeledContent(label) {
      if key == .cursor {
        Button(settings.text("Automatic")) { perform(.set(.cursor, "auto")) }
          .disabled(look.cursorColor == nil)
      }
      Text(verbatim: String(format: "#%06X", rgb)).monospaced()
        .foregroundStyle(.secondary).textSelection(.enabled)
      ColorPicker(label, selection: binding, supportsOpacity: false).labelsHidden()
    }
  }

  @ViewBuilder var fontControls: some View {
    let family = Binding<String>(
      get: { look.fontFamily },
      set: { perform(.set(.family, $0.isEmpty ? "default" : $0)) })
    Picker(settings.text("Font family"), selection: family) {
      Text(verbatim: "JetBrains Mono (\(settings.text("Built-in")))").tag("")
      Divider()
      ForEach(AppearanceChoices.fonts, id: \.self) { font in
        Text(verbatim: font).tag(font)
      }
    }.pickerStyle(.menu)
    Divider()
    let range = TerminalViewCommand.Key.sizes
    let size = Binding<Int>(get: { look.fontSize }, set: { perform(.set(.size, String($0))) })
    LabeledContent(settings.text("Size")) {
      Slider(
        value: Binding(get: { Double(size.wrappedValue) }, set: { size.wrappedValue = Int($0) }),
        in: Double(range.lowerBound)...Double(range.upperBound), step: 1
      ) {
        Text(settings.text("Size"))
      }.labelsHidden().frame(maxWidth: 262)
      Text(verbatim: "\(look.fontSize) pt").monospacedDigit().frame(width: 48, alignment: .trailing)
      Stepper(settings.text("Size"), value: size, in: range).labelsHidden()
    }
  }
}
