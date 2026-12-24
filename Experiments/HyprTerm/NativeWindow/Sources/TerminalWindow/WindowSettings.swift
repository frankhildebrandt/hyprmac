import Foundation
import HyprConfig
import HyprIPC

public struct WindowSettings: Sendable {
  public private(set) var appearance: TerminalAppearance
  /// The line and reason why the defaults apply instead of the file.
  public let configError: String?
  let toolKeys: [String: ToolShortcut]
  public let linkTarget: BrowserLinkTarget
  public let tools: [TerminalTool]
  public let sessionKey: String
  public let backgroundKey: String
  public let closeKey: String
  public let copyKey: String
  public let pasteKey: String
  public var backgroundOpacity: Double { appearance.opacity }
  public var shaderStyle: ShaderStyle { shaderStyle(in: nil) }
  public var backgroundShader: BackgroundShader { shaderStyle.shader }
  public var backgroundShaderOpacity: Double { shaderStyle.opacity }
  private let translations: AppText
  private var projects: ProjectShaders

  /// Read local menu bindings and window options at launch.
  public init(config: URL, bundle: Bundle = .main) {
    var settings = Options()
    var problem: String?
    do { settings = try Self.read(config) } catch { problem = error.localizedDescription }
    configError = problem
    translations = AppText(settings.language, bundle: bundle)
    linkTarget = settings.linkTarget
    toolKeys = settings.toolKeys
    tools = settings.tools
    sessionKey = settings.keys[TerminalSessionCommand.showName] ?? ""
    backgroundKey = settings.keys[TerminalSessionCommand.backgroundName] ?? ""
    closeKey = settings.keys[TerminalWindowCommand.close.action.name] ?? ""
    copyKey = settings.keys[TerminalCommand.copy.rawValue] ?? ""
    pasteKey = settings.keys[TerminalCommand.paste.rawValue] ?? ""
    appearance = settings.appearance
    projects = ProjectShaders(settings.projects, fallback: appearance.backdrop)
  }

  /// Rebuild only the inherited project defaults, preserving bindings and shader controls.
  public func applying(_ appearance: TerminalAppearance) -> Self {
    var updated = self
    updated.appearance = appearance
    if self.appearance.backdrop != appearance.backdrop {
      updated.projects = ProjectShaders(projects.rules, fallback: appearance.backdrop)
    }
    return updated
  }

  public func text(_ english: String) -> String { translations(english) }

  public func shaderStyle(in directory: URL?) -> ShaderStyle {
    let rule = projects.match(for: directory?.standardizedFileURL.pathComponents ?? [])
    return appearance.controls.apply(to: rule.style, baseColor: appearance.backgroundColor)
      .shaderStyle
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
    return appearance.controls.apply(
      to: style, baseColor: appearance.backgroundColor, overrides: file?.declarations.controls)
  }
}
