import HyprIPC
import SwiftUI

@MainActor public struct AppearanceSettings: View {
  let settings: WindowSettings
  @ObservedObject var preferences: AppearancePreferences
  @ObservedObject var tabs: AppearanceTabs
  @State private var failed = false

  public init(settings: WindowSettings, preferences: AppearancePreferences, tabs: AppearanceTabs) {
    self.settings = settings
    self.preferences = preferences
    self.tabs = tabs
  }

  var look: TerminalAppearance { preferences.value }

  public var body: some View {
    VStack(spacing: 0) {
      Picker(settings.text("Appearance"), selection: $tabs.section) {
        Text(settings.text("Background")).tag(AppearanceSection.background)
        Text(settings.text("Colors")).tag(AppearanceSection.colors)
        Text(settings.text("Font")).tag(AppearanceSection.font)
      }
      .labelsHidden()
      .pickerStyle(.segmented)
      .controlSize(.large)
      .padding(.vertical, 16)

      SampleView(look: preferences.preview, settings: settings)
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          switch tabs.section {
          case .background: backgroundControls
          case .colors: colorControls
          case .font: fontControls
          }
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .id(tabs.section)
      Divider()
      footer
    }
    .padding(.horizontal, 20)
    .frame(width: 504)
  }

  func perform(_ action: TerminalViewCommand) {
    do {
      try preferences.perform(action) { tabs.section = $0 }
      failed = false
    } catch { failed = true }
  }

  private var footer: some View {
    VStack(alignment: .leading, spacing: 12) {
      if failed {
        Text(settings.text("Unable to apply this setting.")).foregroundStyle(.red)
      } else {
        Text(settings.text("Changes apply to this window. Save to use them in new windows."))
          .font(.callout).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        Menu(settings.text("Restore")) {
          Button(settings.text("Load Saved Default")) { perform(.restore) }
          Button(settings.text("Use Lua Settings")) { perform(.reset) }
        }.fixedSize()
        Spacer()
        Button {
          perform(.save)
        } label: {
          if preferences.saved {
            Label(settings.text("Saved"), systemImage: "checkmark")
          } else {
            Text(settings.text("Save as Default"))
          }
        }
        .buttonStyle(.borderedProminent)
      }
    }.padding(.vertical, 16)
  }
}
