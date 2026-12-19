import Foundation
import HyprConfig
import HyprIPC

extension WindowSettings {
  struct Options {
    var language: AppLanguage?
    var opacity: Double?
    var shader: BackgroundShader?
    var shaderOpacity: Double?
    var projects: [ProjectShaders.Rule] = []
    var controls = ShaderOptions()
    var keys: [String: String] = [:]
  }

  static func read(_ file: URL) -> Options? {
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
      case ("bind", _):
        let action = fields[2]
        guard action == "app.close_terminal" || TerminalCommand(rawValue: action) != nil,
          options.keys[action] == nil,
          let shortcut = fields[1].lowercased().wholeMatch(of: /cmd\+([a-z])/),
          !options.keys.values.contains(String(shortcut.1))
        else { return nil }
        options.keys[action] = String(shortcut.1)
      default: return nil
      }
    }
    return options
  }
}
