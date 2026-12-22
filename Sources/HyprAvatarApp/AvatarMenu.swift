import AppKit
import HyprAvatarControl
import HyprConfig

/// Every entry sends the same command as the command line. Key equivalents belong to Lua.
@MainActor final class AvatarMenu: NSObject {
  private let send: ([String]) -> Void
  private var menu = NSMenu()

  init(send: @escaping ([String]) -> Void) { self.send = send }

  func update(_ settings: AvatarSettings) {
    let text = AppText(settings.language)
    menu = NSMenu()
    let app = section("HyprAvatar")
    add(app, text("Show Stage"), .activate)
    add(app, text("Reload Configuration"), .reload)
    app.addItem(.separator())
    add(app, text("Quit HyprAvatar"), .quit)

    let scene = section(text("Scene"))
    for name in settings.lights.names {
      let title = LightTable.builtIn.contains(name) ? text(name.capitalized) : name
      add(scene, title, .light, name)
    }
    scene.addItem(.separator())
    add(scene, text("Reset Scene"), .resetScene)

    let gestures = section(text("Gestures"))
    for gesture in Gesture.allCases {
      add(gestures, text(gesture.rawValue.capitalized), .gesture, gesture.rawValue)
    }
    let camera = section(text("Camera"))
    for shot in CameraShot.allCases {
      add(camera, text(Self.title(of: shot)), .camera, shot.rawValue)
    }
    NSApp.mainMenu = menu
  }

  private static func title(of shot: CameraShot) -> String {
    switch shot {
    case .full: "Full Figure"
    case .half: "Upper Body"
    case .close: "Face"
    case .wide: "Whole Room"
    case .side: "From the Side"
    }
  }

  private func section(_ title: String) -> NSMenu {
    let section = NSMenu(title: title)
    let item = NSMenuItem()
    item.submenu = section
    menu.addItem(item)
    return section
  }

  private func add(_ menu: NSMenu, _ title: String, _ command: AvatarCommand, _ value: String...) {
    let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: "")
    item.target = self
    item.representedObject = [command.rawValue] + value
    menu.addItem(item)
  }

  @objc private func invoke(_ item: NSMenuItem) {
    if let args = item.representedObject as? [String] { send(args) }
  }
}
