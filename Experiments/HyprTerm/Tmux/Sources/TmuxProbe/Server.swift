import Foundation

struct Failure: Error, CustomStringConvertible {
  let description: String
  init(_ message: String) { description = message }
}

func waitFor(_ label: String, until ready: () throws -> Bool) throws {
  let deadline = ContinuousClock.now + .seconds(5)
  while try !ready() {
    guard ContinuousClock.now < deadline else { throw Failure("Timeout: \(label)") }
    usleep(2_000)
  }
}

final class Server {
  let home = URL(filePath: "/private/tmp/hypr-\(UUID())")
  private let binary: URL
  private var server: Process?

  init() throws {
    guard let path = ProcessInfo.processInfo.environment["TMUX_BIN"], path.hasPrefix("/") else {
      throw Failure("Set TMUX_BIN to the absolute path of tmux")
    }
    binary = URL(filePath: path)
    guard mkdir(home.path, 0o700) == 0 else { throw Failure("mkdir") }
  }

  func process(_ args: [String]) -> Process {
    let task = Process()
    task.executableURL = binary
    task.currentDirectoryURL = home
    task.arguments = ["-S", home.path + "/socket", "-f", "/dev/null", "-u"] + args
    task.environment = [
      "PATH": "/usr/bin:/bin", "HOME": home.path, "SHELL": "/bin/sh",
      "TERM": "xterm-256color", "LC_ALL": "en_US.UTF-8",
    ]
    task.standardInput = FileHandle.nullDevice
    task.standardOutput = FileHandle.nullDevice
    return task
  }

  /// Keep the server in the foreground and pass multiple arguments to bypass shell parsing.
  func start(fixture: URL) throws {
    let task = process(["-D"])
    try task.run()
    server = task
    try waitFor("server socket") {
      guard task.isRunning else { throw Failure("Server exited: \(task.terminationStatus)") }
      return FileManager.default.fileExists(atPath: home.path + "/socket")
    }
    try command("set", "-g", "status", "off")
    try command("set", "-g", "history-limit", "1000")
    try command("new-session", "-d", "-x", "120", "-y", "40", fixture.path, "--raw")
  }

  @discardableResult
  func command(_ args: String...) throws -> String {
    let task = process(["-N"] + args)
    let pipe = Pipe()
    task.standardOutput = pipe
    try task.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { throw Failure("tmux \(args)") }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .newlines)
  }

  func stop() throws {
    if let server, server.isRunning {
      server.terminate()
      server.waitUntilExit()
    }
    guard FileManager.default.fileExists(atPath: home.path) else { return }
    try FileManager.default.removeItem(at: home)
  }

  deinit {
    try? stop()
  }
}
