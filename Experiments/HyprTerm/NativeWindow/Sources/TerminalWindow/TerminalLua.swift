import Foundation
import HyprConfig
import HyprIPC

extension WindowSettings {
  struct Options {
    var language: AppLanguage?
    var linkTarget: BrowserLinkTarget?
    var appearance = TerminalAppearance()
    var projects: [ProjectShaders.Rule] = []
    var keys: [String: String] = [:]
    var tools: [TerminalTool] = []
    var toolKeys: [String: ToolShortcut] = [:]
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
      local function tool(name, value, ...)
        assert(select("#", ...) == 0 and type(name) == "string" and type(value) == "table")
        local types = {program="string", args="table", directory="string", reuse="boolean"}
        for k, v in pairs(value) do assert(types[k] == type(v)) end
        assert(value.program and value.directory ~= "")
        local args = value.args or {}
        local count = 0
        for k, v in pairs(args) do
          assert(type(k) == "number" and k > 0 and k % 1 == 0 and k <= #args)
          assert(type(v) == "string")
          count = count + 1
        end
        assert(count == #args)
        record("tool")(name, value.program, value.directory or "", value.reuse ~= false, unpack(args))
      end
      setfenv(config, {option=record("option"), bind=record("bind"), project=project, shader=shader, tool=tool})
      """#
    guard let lines = try? LuaReader.read(file, declarations: declarations) else { return nil }
    var options = Options()
    var paths = Set<[String]>()
    var seen = Set<TerminalViewCommand.Key>()
    var names = Set<String>()
    for fields in lines {
      if fields.count == 4, fields[0] == "bind", fields[2] == TerminalToolCommand.action.name {
        guard let key = ToolShortcut(fields[1]), options.toolKeys[fields[3]] == nil,
          !options.toolKeys.values.contains(key)
        else { return nil }
        options.toolKeys[fields[3]] = key
        continue
      }
      if fields.first == "tool" {
        guard let tool = TerminalTool(fields), names.insert(tool.name).inserted else { return nil }
        options.tools.append(tool)
        continue
      }
      if fields.first == "shader" {
        guard fields.count > 2,
          options.appearance.controls.add(fields[1], fields: Array(fields.dropFirst(2)))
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
      case ("option", "link_target") where options.linkTarget == nil:
        guard let target = BrowserLinkTarget(rawValue: fields[2]) else { return nil }
        options.linkTarget = target
      case ("option", _):
        guard let key = TerminalViewCommand.Key(rawValue: fields[1]), seen.insert(key).inserted,
          (try? options.appearance.set(key, to: fields[2])) != nil
        else { return nil }
      case ("bind", _):
        let action = fields[2]
        guard
          action == "app.close_terminal" || TerminalCommand(rawValue: action) != nil
            || action == TerminalSessionCommand.showName
            || action == TerminalSessionCommand.backgroundName,
          options.keys[action] == nil,
          let shortcut = fields[1].lowercased().wholeMatch(of: /cmd\+([a-z])/),
          !options.keys.values.contains(String(shortcut.1))
        else { return nil }
        options.keys[action] = String(shortcut.1)
      default: return nil
      }
    }
    for (name, shortcut) in options.toolKeys {
      guard names.contains(name) else { return nil }
      if shortcut.modifiers == .command && options.keys.values.contains(shortcut.key) { return nil }
    }
    return options
  }
}
