import Foundation
import HyprConfig

public struct WindowSettings: Sendable {
  public enum BackgroundShader: String, Sendable {
    case none
    case hotPinkClouds = "hot-pink-clouds"
    case turquoiseClouds = "turquoise-clouds"
    case violetClouds = "violet-clouds"
    case blueClouds = "blue-clouds"
    case greenClouds = "green-clouds"
    case amberClouds = "amber-clouds"
    case redClouds = "red-clouds"
  }

  public let closeKey: String
  public let backgroundOpacity: Double
  public let shaderStyle: ShaderStyle
  public var backgroundShader: BackgroundShader { shaderStyle.shader }
  public var backgroundShaderOpacity: Double { shaderStyle.opacity }
  private let translations: AppText

  public var needsBackgroundLayer: Bool { backgroundOpacity < 1 || needsCloudLayer }
  var needsCloudLayer: Bool {
    backgroundOpacity > 0 && shaderStyle.drawsClouds
  }

  /// Read the prototype's local menu binding and window options at launch.
  public init(config: URL, bundle: Bundle = .main) {
    let settings = Self.read(config)
    translations = AppText(settings?.language, bundle: bundle)
    closeKey = settings?.key ?? ""
    backgroundOpacity = settings?.opacity ?? 1
    shaderStyle = ShaderStyle(
      shader: settings?.shader ?? .none, opacity: settings?.shaderOpacity ?? 1)
  }

  public func text(_ english: String) -> String { translations(english) }

  private struct Options {
    var language: AppLanguage?
    var opacity: Double?
    var shader: BackgroundShader?
    var shaderOpacity: Double?
    var key = ""
  }

  private static func read(_ file: URL) -> Options? {
    guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    else { return nil }
    let declarations = #"setfenv(config, {option=record("option"), bind=record("bind")})"#
    guard let lines = try? LuaReader.read(file, declarations: declarations) else { return nil }
    var options = Options()
    for fields in lines {
      guard fields.count == 3 else { return nil }
      switch (fields[0], fields[1]) {
      case ("option", "language") where options.language == nil:
        guard let value = AppLanguage(rawValue: fields[2]) else { return nil }
        options.language = value
      case ("option", "background_opacity") where options.opacity == nil:
        guard let value = Double(fields[2]), (0...1).contains(value) else { return nil }
        options.opacity = value
      case ("option", "background_shader") where options.shader == nil:
        guard let value = BackgroundShader(rawValue: fields[2]) else { return nil }
        options.shader = value
      case ("option", "background_shader_opacity") where options.shaderOpacity == nil:
        guard let value = Double(fields[2]), (0...1).contains(value) else { return nil }
        options.shaderOpacity = value
      case ("bind", _) where options.key.isEmpty && fields[2] == "app.close_terminal":
        guard let shortcut = fields[1].lowercased().wholeMatch(of: /cmd\+([a-z])/) else {
          return nil
        }
        options.key = String(shortcut.1)
      default: return nil
      }
    }
    return options
  }
}
