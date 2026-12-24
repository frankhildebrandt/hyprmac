import Foundation
import HyprIPC

/// Asks GitHub with the command line tool gh. The user has signed in there, so HyprAvatar never sees a key.
struct GitHubTool: Sendable {
  var programs = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]
  var patience = 30.0

  /// Wait for the answer. This belongs on a background queue.
  func ask(_ query: String) throws -> Data {
    guard let program = programs.first(where: FileManager.default.isExecutableFile) else {
      throw CommandError(
        "GitHub needs the command line tool gh. Install it and sign in with gh auth login.")
    }
    let process = Process()
    process.executableURL = URL(filePath: program)
    process.arguments = ["api", "graphql", "-f", "query=" + query]
    let (output, errors) = (Pipe(), Pipe())
    (process.standardOutput, process.standardError) = (output, errors)
    process.standardInput = FileHandle.nullDevice
    try process.run()
    let limit = DispatchWorkItem { process.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + patience, execute: limit)
    /// The answer fills its pipe before the few words of an error could fill theirs.
    let answer = output.fileHandleForReading.readDataToEndOfFile()
    let reason = String(
      decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    limit.cancel()
    guard process.terminationReason == .exit else {
      throw CommandError("GitHub did not answer in time")
    }
    guard process.terminationStatus == 0 else {
      throw CommandError(
        "GitHub: " + reason.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
    }
    return answer
  }
}
