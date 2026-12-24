import Foundation
import HyprIPC
import HyprMacKit

do {
  let args = CommandLine.arguments
  guard args.count == 3, let app = ToolApp(rawValue: args[1]) else {
    throw CommandError("Expected an app name and its build resources directory")
  }
  let directory = URL(filePath: args[2], directoryHint: .isDirectory)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  try app.catalog().write(to: directory.appending(path: "HyprTools.json"), options: .atomic)
} catch {
  FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
  exit(1)
}
