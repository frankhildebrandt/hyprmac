import AppKit
import HyprAvatarControl
import HyprConfig
import HyprIPC
import HyprWindowing

/// The single stage window. HyprMac may tile it, then the stage fills the title bar as well.
@MainActor final class AvatarWindow: NSObject, NSWindowDelegate {
  let stage: StageView
  private let window: NSWindow

  init(files: URL, addons: URL, pictures: URL, betterCam: URL?, remembersFrame: Bool) {
    stage = StageView(files: files, addons: addons, pictures: pictures, betterCam: betterCam)
    window = NSWindow(
      contentRect: CGRect(x: 0, y: 0, width: 960, height: 640),
      styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false
    )
    super.init()
    window.delegate = self
    window.title = "HyprAvatar"
    window.isReleasedWhenClosed = false
    window.contentMinSize = CGSize(width: 240, height: 240)
    window.contentView = stage.view
    window.center()
    if remembersFrame { window.setFrameAutosaveName("Stage") }
  }

  var isKey: Bool { window.isKeyWindow }

  var activity: Message {
    var message: Message = [
      "stage": stage.phase.label, "tiled": window.hyprTitleBarHidden,
      "visible": window.isVisible && !window.isMiniaturized && !NSApp.isHidden,
    ]
    message["stageError"] = stage.problem
    message["liveCamera"] = stage.camera.phase?.rawValue
    message["mirrorCamera"] = stage.face.phase?.rawValue
    message["cameraOutput"] = stage.output.phase?.rawValue
    message["addonErrors"] = stage.addonErrors
    return message
  }

  func show() {
    window.makeKeyAndOrderFront(nil)
    stage.isOpen = true
  }

  func windowWillClose(_ notification: Notification) { stage.isOpen = false }

  func activate() {
    if window.isMiniaturized { window.deminiaturize(nil) }
    show()
    NSApp.activate()
  }

  /// Ask on the stage itself. The sheet waits without taking the focus from another app.
  func ask(
    about addons: [AddonManifest], _ text: AppText, answer: @escaping @MainActor (Bool) -> Void
  ) {
    let alert = NSAlert()
    if addons.count == 1 {
      alert.messageText = text("Install the add-on “%@”?", addons[0].name)
      alert.informativeText = text(
        "It runs its own code on the stage. It cannot reach the network or your files. Later versions of “%@” install without asking.",
        addons[0].id)
    } else {
      alert.messageText = text("Install %@ add-ons?", String(addons.count))
      alert.informativeText = text(
        "%@\n\nThey run their own code on the stage. They cannot reach the network or your files. Later versions install without asking.",
        addons.map(\.name).formatted(.list(type: .and, width: .narrow)))
    }
    alert.addButton(withTitle: text("Install"))
    alert.addButton(withTitle: text("Cancel"))
    if !window.isVisible { window.orderFront(nil) }
    NSApp.requestUserAttention(.informationalRequest)
    alert.beginSheetModal(for: window) {
      if $0 != .abort { answer($0 == .alertFirstButtonReturn) }
    }
  }

  /// Ask for the key of the voice on the stage. The answer without a key removes the last one, Cancel gives none.
  func askForVoiceKey(
    _ text: AppText, of service: VoiceService, answer: @escaping @MainActor (String?) -> Void
  ) {
    guard window.attachedSheet == nil else { return }
    let alert = NSAlert()
    let field = KeyField(frame: CGRect(x: 0, y: 0, width: 300, height: 24))
    alert.messageText = text("Key for the voice")
    alert.informativeText =
      switch service {
      case .cloud:
        text(
          "The figure speaks with Google Cloud Text-to-Speech. Everything it says goes to Google and may cost money. The key stays in the keychain of this Mac."
        )
      case .gemini:
        text(
          "The figure speaks with the Gemini API of Google. Everything it says goes to Google and may cost money. The key stays in the keychain of this Mac."
        )
      case .elevenLabs:
        text(
          "The figure speaks with ElevenLabs. Everything it says goes to ElevenLabs and may cost money. The key stays in the keychain of this Mac."
        )
      }
    alert.accessoryView = field
    for title in ["Save", "Cancel", "Remove Key"] { alert.addButton(withTitle: text(title)) }
    alert.window.initialFirstResponder = field
    if !window.isVisible { window.orderFront(nil) }
    NSApp.requestUserAttention(.informationalRequest)
    alert.beginSheetModal(for: window) { response in
      let key = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
      if response == .alertFirstButtonReturn, !key.isEmpty { answer(key) }
      if response == .alertThirdButtonReturn { answer(nil) }
    }
  }

  /// An open question would keep the app from quitting. Without an answer it comes back at the next launch.
  func withdrawQuestion() {
    if let sheet = window.attachedSheet { window.endSheet(sheet, returnCode: .abort) }
  }

  func applyTiles(_ numbers: Set<Int>) {
    window.setHyprTiled(numbers.contains(window.windowNumber))
  }
}
