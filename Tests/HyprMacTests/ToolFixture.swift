import Foundation
import HyprIPC

@testable import HyprMacKit

/// Empty by default. A fixture can add simulated installs and real private IPC servers.
final class ToolFixture {
  let session = UUID()
  let applications: URL

  init() throws {
    let root = Endpoint.desktop.directory(session: session)
    applications = root.appending(path: "Applications")
    try FileManager.default.createDirectory(
      at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    try FileManager.default.createDirectory(at: applications, withIntermediateDirectories: false)
  }

  func client(_ arguments: [String]) -> Process {
    let task = Process()
    let products = Bundle(for: ToolFixture.self).bundleURL.deletingLastPathComponent()
    task.executableURL = products.appending(path: "hyprmacctl")
    task.arguments = arguments
    task.environment = ["HYPRMAC_TEST_SESSION": session.uuidString]
    return task
  }

  func run(_ arguments: [String], input: String = "", standardError: Pipe? = nil) throws
    -> (status: Int32, output: String)
  {
    let task = client(arguments)
    let pipe = Pipe()
    let output = Pipe()
    task.standardInput = pipe
    task.standardOutput = output
    task.standardError = standardError ?? output
    try task.run()
    try pipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
    try pipe.fileHandleForWriting.close()
    let data = try output.fileHandleForReading.readToEnd() ?? Data()
    task.waitUntilExit()
    return (task.terminationStatus, String(decoding: data, as: UTF8.self))
  }

  func call(_ name: String, arguments: Message) throws -> Message {
    let request = try Wire.encode([
      "jsonrpc": "2.0", "id": 9, "method": "tools/call",
      "params": ["name": name, "arguments": arguments] as Message,
    ])
    let response = try run(["mcp"], input: request + "\n")
    return try Wire.decode(response.output)
  }

  @discardableResult
  func install(_ app: ToolApp, catalog: Data? = nil, identifier: String? = nil) throws -> URL {
    let manager = FileManager.default
    let contents = applications.appending(path: app.rawValue + ".app/Contents")
    let binaries = contents.appending(path: "MacOS")
    let resources = contents.appending(path: "Resources")
    try manager.createDirectory(at: binaries, withIntermediateDirectories: true)
    try manager.createDirectory(at: resources, withIntermediateDirectories: true)
    let info = [
      "CFBundlePackageType": "APPL", "CFBundleIdentifier": identifier ?? app.bundleIdentifier,
      "CFBundleExecutable": app.rawValue,
    ]
    let data = try PropertyListEncoder().encode(info)
    try data.write(to: contents.appending(path: "Info.plist"))
    let file = binaries.appending(path: app.rawValue)
    try Data("fixture".utf8).write(to: file)
    try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
    try catalog?.write(to: resources.appending(path: "HyprTools.json"))
    return contents
  }

  deinit {
    for endpoint in [Endpoint.desktop, .browser, .terminal(getpid()), .voice, .avatar] {
      try? FileManager.default.removeItem(at: endpoint.directory(session: session))
    }
  }
}
