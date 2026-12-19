import CoreText
import Foundation
import HyprIPC
import VTSession

public struct TerminalAppearance: Equatable, Sendable {
  public private(set) var fontFamily = ""
  public private(set) var fontSize = 16
  public private(set) var foregroundColor: UInt32 = 0xE2_E6EF
  public private(set) var backgroundColor = ShaderStyle.defaultColor
  public private(set) var cursorColor: UInt32?

  var controls = ShaderOptions()
  public internal(set) var shader = WindowSettings.BackgroundShader.none
  public private(set) var opacity = 1.0
  public private(set) var shaderOpacity = 1.0

  public init() {}

  /// CoreText otherwise silently substitutes a different family when a name is missing.
  static func isMonospaced(_ name: String) -> Bool {
    let font = CTFontCreateWithName(name as CFString, 16, nil)
    return CTFontCopyFamilyName(font) as String == name
      && CTFontGetSymbolicTraits(font).contains(.traitMonoSpace)
  }

  func applyColors(to terminal: Terminal) throws {
    try terminal.setColors(
      foreground: foregroundColor, background: backgroundColor, cursor: cursorColor)
  }

  var backdrop: BackgroundStyle {
    BackgroundStyle(
      opacity: opacity, shaderStyle: ShaderStyle(shader: shader, opacity: shaderOpacity))
  }

  /// The personal Lua file, the settings panel and IPC share a single value parser.
  public mutating func set(_ key: TerminalViewCommand.Key, to value: String) throws {
    let invalid = CommandError("Invalid HyprTerm appearance value for " + key.rawValue)
    guard key.accepts(value) else { throw invalid }
    switch key {
    case .shader:
      guard let shader = WindowSettings.BackgroundShader(rawValue: value) else { throw invalid }
      self.shader = shader
    case .opacity, .shaderOpacity:
      guard let number = Double(value) else { throw invalid }
      if key == .opacity { opacity = number } else { shaderOpacity = number }
    case .family:
      guard value == "default" || Self.isMonospaced(value) else { throw invalid }
      fontFamily = value == "default" ? "" : value
    case .size:
      guard let points = Int(value) else { throw invalid }
      fontSize = points
    case .cursor where value == "auto": cursorColor = nil
    case .foreground, .background, .cursor:
      guard let rgb = UInt32(value.dropFirst(), radix: 16) else { throw invalid }
      if key == .foreground {
        foregroundColor = rgb
      } else if key == .background {
        backgroundColor = rgb
      } else {
        cursorColor = rgb
      }
    }
  }
}
