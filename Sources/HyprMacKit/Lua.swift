import Foundation

/// A fresh interpreter collects declarations. No application commands run while loading.
enum Lua {
  static let program = #"""
    local lines, size = {}, 0
    local function record(kind)
      return function(...)
        local fields = {kind}
        for i=1,select("#",...) do
          local v = tostring(select(i,...))
          assert(not v:find("[%c]"),"Invalid control character")
          fields[#fields+1] = v
        end
        local line = table.concat(fields,"\t")
        size = size + #line + 1
        assert(size < 65536,"Too many declarations")
        lines[#lines+1] = line
      end
    end
    local function workspace(name, options, ...)
      assert(type(name) == "string" or type(name) == "number", "Expected a workspace name")
      assert(type(options) == "table" and select("#", ...) == 0, "Expected workspace options")
      for key, value in pairs(options) do
        assert(key == "monitor" or key == "layout", "Unknown workspace option: "..tostring(key))
        assert(type(value) == "string", "Expected a string for "..key)
      end
      record("workspace")(name, options.monitor, options.layout or "dwindle")
    end
    local source = io.read(262145) or ""
    assert(#source <= 262144 and source:byte(1) ~= 27, "Expected Lua source up to 256 KiB")
    local config = assert(loadstring(source,"@config.lua"))
    setfenv(config, {option=record("option"),bind=record("bind"),rule=record("rule"),
      workspace=workspace,
      stream=record("stream"),live_resize=record("live_resize"),bezier=record("bezier"),
      pairs=pairs,ipairs=ipairs,tostring=tostring,tonumber=tonumber,
      math=math,string=string,table=table})
    debug.sethook(function() error("Instruction budget exceeded") end,"",1000000)
    config()
    io.write(table.concat(lines,"\n"))
    """#

  static func read(_ url: URL) throws -> [[String]] {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/opt/homebrew/opt/luajit/bin/luajit")
    process.arguments = ["-joff", "-e", program]
    process.environment = [:]
    let source = try FileHandle(forReadingFrom: url)
    defer { try? source.close() }
    process.standardInput = source
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
      if process.isRunning { process.terminate() }
    }
    let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CommandError(String(text.prefix(512))) }
    return text.split(separator: "\n").map {
      $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    }
  }
}
