import AppKit
import Combine
import HyprIPC

public typealias AppearanceSection = TerminalViewCommand.Section

@MainActor public final class AppearanceTabs: ObservableObject {
  @Published public var section: AppearanceSection = .background
  public init() {}
}

@MainActor public func terminalMenu(
  _ settings: WindowSettings, tabs: AppearanceTabs = AppearanceTabs(),
  show: @escaping (AppearanceSection) -> Void = { _ in }
) -> NSMenu {
  func choose(_ section: AppearanceSection) {
    tabs.section = section
    show(section)
  }
  let menu = NSMenu()
  let application = NSMenu(title: "HyprTerm")
  application.addItem(AppearanceItem(settings.text("Settings…")) { show(tabs.section) })
  application.addItem(.separator())
  application.addItem(
    withTitle: settings.text("Quit HyprTerm"), action: #selector(NSApplication.terminate(_:)),
    keyEquivalent: "")
  menu.addItem(withTitle: application.title, action: nil, keyEquivalent: "").submenu = application

  let file = NSMenu(title: settings.text("File"))
  file.addItem(
    withTitle: settings.text("Close Window"), action: #selector(NSWindow.performClose(_:)),
    keyEquivalent: settings.closeKey)
  menu.addItem(withTitle: file.title, action: nil, keyEquivalent: "").submenu = file

  let edit = NSMenu(title: settings.text("Edit"))
  edit.addItem(
    withTitle: settings.text("Copy"), action: #selector(NSText.copy(_:)),
    keyEquivalent: settings.copyKey)
  edit.addItem(
    withTitle: settings.text("Paste"), action: #selector(NSText.paste(_:)),
    keyEquivalent: settings.pasteKey)
  menu.addItem(withTitle: edit.title, action: nil, keyEquivalent: "").submenu = edit
  let view = NSMenu(title: settings.text("View"))
  view.addItem(AppearanceItem(settings.text("Background…")) { choose(.background) })
  view.addItem(AppearanceItem(settings.text("Colors…")) { choose(.colors) })
  view.addItem(AppearanceItem(settings.text("Font…")) { choose(.font) })
  menu.addItem(withTitle: view.title, action: nil, keyEquivalent: "").submenu = view
  return menu
}

@MainActor private final class AppearanceItem: NSMenuItem {
  private var open: (() -> Void)?

  convenience init(_ title: String, open: @escaping () -> Void) {
    self.init(title: title, action: #selector(choose), keyEquivalent: "")
    self.open = open
    target = self
  }

  @objc private func choose(_ sender: Any?) { open?() }
}
