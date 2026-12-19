import Foundation
import HyprConfig

public struct WindowSettings: Sendable {
  public let closeKey: String
  public let backgroundOpacity: Double
  public var shaderStyle: ShaderStyle { shaderStyle(in: nil) }
  public var backgroundShader: BackgroundShader { shaderStyle.shader }
  public var backgroundShaderOpacity: Double { shaderStyle.opacity }
  private let translations: AppText
  private let projects: ProjectShaders
  private let controls: ShaderOptions

  /// Read the prototype's local menu binding and window options at launch.
  public init(config: URL, bundle: Bundle = .main) {
    let settings = Self.read(config)
    translations = AppText(settings?.language, bundle: bundle)
    closeKey = settings?.key ?? ""
    backgroundOpacity = settings?.opacity ?? 1
    let shaderStyle = ShaderStyle(
      shader: settings?.shader ?? .none, opacity: settings?.shaderOpacity ?? 1)
    let fallback = BackgroundStyle(opacity: backgroundOpacity, shaderStyle: shaderStyle)
    projects = ProjectShaders(settings?.projects ?? [], fallback: fallback)
    controls = settings?.controls ?? ShaderOptions()
  }

  public func text(_ english: String) -> String { translations(english) }

  public func shaderStyle(in directory: URL?) -> ShaderStyle {
    let rule = projects.match(for: directory?.standardizedFileURL.pathComponents ?? [])
    return controls.apply(to: rule.style).shaderStyle
  }

  /// Resolve the nearest project file off the main actor and the PTY queue.
  public func background(in directory: URL?) -> BackgroundStyle {
    background(in: directory, pick: { _ in .random })
  }

  func background(in directory: URL?, pick: ([String]) -> BackgroundShader) -> BackgroundStyle {
    let root = directory?.resolvingSymlinksInPath().standardizedFileURL
    let rule = projects.match(for: root?.pathComponents ?? [])
    let file = root.flatMap { ProjectFile.nearest(to: $0, fallback: rule.style) }
    var style = file?.declarations.background ?? rule.style
    if style.shaderStyle.shader == .random {
      let scope = file?.root.pathComponents ?? rule.path ?? ProjectFile.repository(at: root)
      let shader = ShaderStyle(shader: pick(scope), opacity: style.shaderStyle.opacity)
      style = BackgroundStyle(opacity: style.opacity, shaderStyle: shader)
    }
    return controls.apply(to: style, overrides: file?.declarations.controls)
  }
}
