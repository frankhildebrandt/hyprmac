import AppKit
import HyprConfig
import HyprIPC
import SwiftUI

@MainActor final class DictationPanel {
  private let primary = OverlayPanel()
  private let transcript = OverlayPanel()

  func show(_ state: VoiceState, text: AppText, send: @escaping (VoiceCommand) -> Void) {
    guard state.visible, let main = NSScreen.screens.first else {
      primary.hide()
      transcript.hide()
      return
    }

    func convert(_ bounds: CGRect) -> CGRect {
      OverlayPlacement.appKitRect(bounds, primaryHeight: main.frame.height)
    }
    let field = state.overlayTarget(
      frontmost: NSWorkspace.shared.frontmostApplication?.processIdentifier)
    let anchor = field?.anchor.map(convert)
    let target = field?.windowBounds.map(convert)
    let screen =
      (anchor ?? target).flatMap { rect in
        NSScreen.screens.first { $0.frame.contains(CGPoint(x: rect.midX, y: rect.midY)) }
      } ?? NSScreen.main ?? main
    let available = screen.visibleFrame

    if state.overlay == .notice {
      transcript.hide()
      let frame = OverlayPlacement.frame(for: anchor, available: available, size: VoiceHUD.size)
      primary.show(
        VoiceHUD(state: state, text: text, send: send), at: frame,
        radius: 25, interactive: true)
      return
    }

    let pair = OverlayPlacement.panels(
      for: anchor, window: target, available: available, modes: !state.modes.isEmpty)
    primary.show(
      LiveMeter(state: state, text: text) { send(.mode) }, at: pair.meter, radius: 27,
      interactive: state.canChangeMode)
    guard state.overlay == .meterAndTranscript else {
      transcript.hide()
      return
    }
    let id = state.dictation.id
    let view = LiveTranscript(state: state, width: pair.transcript.width) { [weak transcript] h in
      if state.dictation.id == id { transcript?.fit(height: h) }
    }
    let height = transcript.isVisible ? transcript.frame.height : TranscriptLines.height(rows: 1)
    var frame = pair.transcript
    frame.origin.y = frame.maxY - height
    frame.size.height = height
    transcript.show(view.id(id), at: frame, radius: 21)
  }
}
