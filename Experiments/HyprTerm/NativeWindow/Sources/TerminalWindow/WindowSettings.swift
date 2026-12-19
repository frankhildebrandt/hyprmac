import Foundation
import HyprConfig

public struct WindowSettings: Sendable {
  public enum BackgroundShader: String, CaseIterable, Sendable {
    case none
    case random
    case hotPinkClouds = "hot-pink-clouds"
    case turquoiseClouds = "turquoise-clouds"
    case violetClouds = "violet-clouds"
    case blueClouds = "blue-clouds"
    case greenClouds = "green-clouds"
    case amberClouds = "amber-clouds"
    case redClouds = "red-clouds"

    public var isEffect: Bool { self != .none && self != .random }
  }

  public let closeKey: String
  public let backgroundOpacity: Double
  public let shaderStyle: ShaderStyle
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
    shaderStyle = ShaderStyle(
      shader: settings?.shader ?? .none, opacity: settings?.shaderOpacity ?? 1)
    let fallback = BackgroundStyle(opacity: backgroundOpacity, shaderStyle: shaderStyle)
    projects = ProjectShaders(settings?.projects ?? [], fallback: fallback)
    controls = settings?.controls ?? ShaderOptions()
  }

  public func text(_ english: String) -> String { translations(english) }

  public func shaderStyle(in directory: URL?) -> ShaderStyle {
    projects.match(for: directory?.standardizedFileURL.pathComponents ?? []).style.shaderStyle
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

  private struct Options {
    var language: AppLanguage?
    var opacity: Double?
    var shader: BackgroundShader?
    var shaderOpacity: Double?
    var projects: [ProjectShaders.Rule] = []
    var controls = ShaderOptions()
    var key = ""
  }

  private static func read(_ file: URL) -> Options? {
    guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    else { return nil }
    let declarations = #"""
      local function project(path, options, ...)
        assert(type(path) == "string" and select("#", ...) == 0, "Expected a project path and options")
        assert(type(options) == "table" and next(options), "Expected shader options")
        local types = {background_shader="string", background_shader_opacity="number", background_opacity="number"}
        for key, value in pairs(options) do
          assert(types[key] == type(value) and value ~= "", "Invalid project shader option")
        end
        record("project")(path, options.background_shader or "",
          options.background_shader_opacity or "", options.background_opacity or "")
      end
      local function shader(name, values, ...)
        assert(type(name) == "string" and select("#", ...) == 0 and type(values) == "table")
        local args = {name}
        for key,value in pairs(values) do
          assert(type(key) == "string" and type(value) == "number" and #args < 9)
          args[#args + 1] = key
          args[#args + 1] = value
        end
        record("shader")(unpack(args))
      end
      setfenv(config, {option=record("option"), bind=record("bind"), project=project, shader=shader})
      """#
    guard let lines = try? LuaReader.read(file, declarations: declarations) else { return nil }
    var options = Options()
    var paths = Set<[String]>()
    for fields in lines {
      if fields.first == "shader" {
        guard fields.count > 2, options.controls.add(fields[1], fields: Array(fields.dropFirst(2)))
        else { return nil }
        continue
      }
      if fields.first == "project" {
        guard let rule = ProjectShaders.Rule(fields), paths.insert(rule.path).inserted else {
          return nil
        }
        options.projects.append(rule)
        continue
      }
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
