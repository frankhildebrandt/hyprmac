import AppKit
import HyprAvatarControl
import HyprConfig
import HyprIPC
import UniformTypeIdentifiers

/// Every entry sends the same command as the command line. Key equivalents belong to Lua.
@MainActor final class AvatarMenu: NSObject {
  private let send: ([String]) -> Void
  private var menu = NSMenu()
  private var microphone: NSMenuItem?

  /// The entry has a check mark while the figure follows the microphone.
  var isListening = false {
    didSet { microphone?.state = isListening ? .on : .off }
  }

  init(send: @escaping ([String]) -> Void) { self.send = send }

  func update(_ settings: AvatarSettings, addons: [AddonManifest], voice: Voice?) {
    let text = AppText(settings.language)
    menu = NSMenu()
    let app = section("HyprAvatar")
    add(app, text("Show Stage"), .activate)
    add(app, text("Reload Configuration"), .reload)
    microphone = add(app, text("Lips Follow the Microphone"), .microphone, "toggle")
    app.addItem(.separator())
    add(app, text("Quit HyprAvatar"), .quit)

    let scene = section(text("Scene"))
    for name in settings.lights.names {
      let title = LightTable.builtIn.contains(name) ? text(name.capitalized) : name
      add(scene, title, .light, name)
    }
    scene.addItem(.separator())
    choose(scene, text("Show Slide…"), #selector(chooseMedium), for: .setDisplay)
    add(scene, text("Close Display"), .removeDisplay)
    scene.addItem(.separator())
    choose(scene, text("Open Presentation…"), #selector(chooseDocument), for: .openDeck)
    add(scene, text("Next Slide"), .goDeck, "next")
    add(scene, text("Previous Slide"), .goDeck, "previous")
    add(scene, text("End Presentation"), .closeDeck)
    choose(scene, text("Export as Film…"), #selector(chooseFilm), for: .exportFilm)
    choose(scene, text("Export Slides as PDF…"), #selector(chooseSlides), for: .exportFilm)
    add(scene, text("Cancel Export"), .cancelFilm)
    scene.addItem(.separator())
    choose(scene, text("Photo as Backdrop…"), #selector(chooseMedium), for: .setPhoto)
    add(scene, text("Remove Photo"), .removePhoto)
    scene.addItem(.separator())
    add(scene, text("Reset Scene"), .resetScene)

    let speech = section(text("Voice"))
    VoiceMenu(text: text, voice: voice) { self.entry($0, .setVoice, [$1]) }.fill(speech)
    speech.addItem(.separator())
    add(speech, text("Key for the Voice…"), .askForVoiceKey)
    let gestures = section(text("Gestures"))
    for gesture in Gesture.allCases {
      add(gestures, text(gesture.rawValue.capitalized), .gesture, gesture.rawValue)
    }
    let moods = section(text("Mood"))
    for mood in Mood.allCases {
      add(moods, text(mood.rawValue.capitalized), .mood, mood.rawValue)
    }
    let effects = section(text("Effects"))
    for effect in Effect.allCases {
      add(effects, text(effect.rawValue.capitalized), .effect, effect.rawValue)
    }
    let camera = section(text("Camera"))
    for shot in CameraShot.allCases {
      add(camera, text(Self.title(of: shot)), .camera, shot.rawValue)
    }
    addAddons(addons, text)
    NSApp.mainMenu = menu
  }

  private func addAddons(_ addons: [AddonManifest], _ text: AppText) {
    let section = section(text("Add-ons"))
    choose(section, text("Install Add-on…"), #selector(chooseAddon), for: .installAddon)
    section.addItem(.separator())
    add(section, "Axo", .use, "axo")
    add(section, text("Empty Stage"), .use, "construct")
    add(section, text("Hologram"), .use, StageDesign.usual)
    for addon in addons {
      if addon.kind == .prop {
        add(section, addon.name, .setProp, #"{"id":"\#(addon.id)"}"#)
      } else {
        add(section, addon.name, .use, addon.id)
      }
    }
  }

  @objc private func chooseAddon(_ item: NSMenuItem) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    guard panel.runModal() == .OK, let folder = panel.url else { return }
    invoke(item, folder.path)
  }

  @objc private func chooseMedium(_ item: NSMenuItem) { chooseFile([.image, .movie], for: item) }
  @objc private func chooseDocument(_ item: NSMenuItem) {
    chooseFile(
      [.pdf] + TalkFile.types.compactMap { UTType(filenameExtension: $0) }, for: item)
  }

  private func chooseFile(_ types: [UTType], for item: NSMenuItem) {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = types
    guard panel.runModal() == .OK, let file = panel.url,
      let value = try? Wire.encode(["file": file.path])
    else { return }
    invoke(item, value)
  }

  @objc private func chooseFilm(_ item: NSMenuItem) { save(.mpeg4Movie, for: item) }
  @objc private func chooseSlides(_ item: NSMenuItem) { save(.pdf, for: item) }

  /// The panel has already asked before it returns an existing file.
  private func save(_ type: UTType, for item: NSMenuItem) {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [type]
    guard panel.runModal() == .OK, let file = panel.url,
      let value = try? Wire.encode(["file": file.path, "replace": true])
    else { return }
    invoke(item, value)
  }

  private static func title(of shot: CameraShot) -> String {
    switch shot {
    case .auto: "Figure and Props"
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

  @discardableResult
  private func add(_ menu: NSMenu, _ title: String, _ command: AvatarCommand, _ value: String...)
    -> NSMenuItem
  {
    let item = entry(title, command, value)
    menu.addItem(item)
    return item
  }

  private func entry(_ title: String, _ command: AvatarCommand, _ value: [String]) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: #selector(invoke(_:)), keyEquivalent: "")
    item.target = self
    item.representedObject = [command.rawValue] + value
    return item
  }

  /// An entry that first opens a file panel for the value of its command.
  private func choose(
    _ menu: NSMenu, _ title: String, _ action: Selector, for command: AvatarCommand
  ) {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
    item.target = self
    item.representedObject = [command.rawValue]
    menu.addItem(item)
  }

  @objc private func invoke(_ item: NSMenuItem) { invoke(item, nil) }

  private func invoke(_ item: NSMenuItem, _ value: String?) {
    guard let args = item.representedObject as? [String] else { return }
    send(args + [value].compactMap(\.self))
  }
}
