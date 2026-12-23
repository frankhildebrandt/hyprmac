import AppKit
import HyprAvatarControl
import HyprConfig

/// The choices for the voice. The current ones have a check mark.
@MainActor struct VoiceMenu {
  let text: AppText
  let voice: Voice?
  /// Makes an entry that sends this choice.
  let entry: (_ title: String, _ choice: String) -> NSMenuItem

  func fill(_ menu: NSMenu) {
    menu.addItem(submenu(text("Model"), VoiceModel.offered.map(model)))
    menu.addItem(submenu(text("Language"), languages))
    menu.addItem(submenu(text("Voice"), speakers(true) + speakers(false)))
  }

  private func model(_ model: VoiceModel) -> NSMenuItem {
    choice(model.title, "model", model.rawValue, isCurrent: model == voice?.model)
  }

  /// In the alphabet of the reader.
  private var languages: [NSMenuItem] {
    let locale = text.locale
    let named = VoiceList.languages.map {
      (code: $0, title: locale.localizedString(forIdentifier: $0) ?? $0)
    }
    return named.sorted { $0.title.compare($1.title, locale: locale) == .orderedAscending }
      .map { choice($0.title, "language", $0.code, isCurrent: $0.code == voice?.language) }
  }

  private func speakers(_ isFemale: Bool) -> [NSMenuItem] {
    [.sectionHeader(title: text(isFemale ? "Female" : "Male"))]
      + Speaker.all.filter { $0.isFemale == isFemale }.map {
        choice($0.name, "voice", $0.name, isCurrent: $0.name == voice?.speaker)
      }
  }

  private func choice(_ title: String, _ field: String, _ value: String, isCurrent: Bool)
    -> NSMenuItem
  {
    let item = entry(title, #"{"\#(field)":"\#(value)"}"#)
    item.state = isCurrent ? .on : .off
    return item
  }

  private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    item.submenu = NSMenu(title: title)
    item.submenu?.items = items
    return item
  }
}
