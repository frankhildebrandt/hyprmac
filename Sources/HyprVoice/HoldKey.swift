import HyprIPC

package struct HoldKey {
  package private(set) var down = false

  package init() {}

  package mutating func command(for binding: String, pressed: Bool) -> VoiceCommand? {
    guard binding == "voice.hold" else { return pressed ? VoiceCommand(rawValue: binding) : nil }
    guard down != pressed else { return nil }
    down = pressed
    return pressed ? .start : .stop
  }
}
