import Foundation
import HyprIPC

/// A fresh interpreter collects declarations. No application commands run while loading.
package enum LuaReader {
  package static func read(
    _ url: URL, declarations: String, app: URL = Bundle.main.bundleURL
  ) throws -> [[String]] {
    let program = #"""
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
      local function load()
        local source = io.read(262145) or ""
        assert(#source <= 262144 and source:byte(1) ~= 27, "Expected Lua source up to 256 KiB")
        local config = assert(loadstring(source,"@config.lua"))
        \#(declarations)
        debug.sethook(function() error("Instruction budget exceeded") end,"",1000000)
        config()
        debug.sethook()
      end
      local function fault(problem)
        debug.sethook()
        local level, frame = 2, nil
        repeat
          frame = debug.getinfo(level, "Sl")
          level = level + 1
        until not frame or frame.source == "@config.lua"
        return "fault\t" .. (frame and frame.currentline or "") .. "\t" .. tostring(problem)
      end
      local ok, problem = xpcall(load, fault)
      if not ok and problem:sub(1, 6) ~= "fault\t" then problem = "fault\t\t" .. problem end
      io.write(ok and table.concat(lines,"\n") or problem)
      os.exit(ok and 0 or 1)
      """#

    let process = Process()
    let helper = app.appending(path: "Contents/Helpers/luajit")
    if app.pathExtension == "app", FileManager.default.fileExists(atPath: helper.path) {
      process.executableURL = helper
    } else {
      process.executableURL = URL(filePath: "/opt/homebrew/opt/luajit/bin/luajit")
    }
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
    guard process.terminationStatus == 0 else { throw failure(process, output: text) }
    return text.split(separator: "\n").map {
      $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
    }
  }

  /// An interpreter that was stopped from outside has written nothing. An empty message would
  /// look like a configuration without errors.
  private static func failure(_ process: Process, output: String) -> CommandError {
    if process.terminationReason == .uncaughtSignal, process.terminationStatus == SIGTERM {
      return CommandError("Lua configuration timed out")
    }
    return LuaFault.reported(output)
  }
}
