import Foundation
import HyprIPC

/// Asks a service with its command line tool. The user has signed in there, so HyprAvatar never sees a key.
struct WorkTool: Sendable {
  var folders = ["/opt/homebrew/bin", "/usr/local/bin"]
  var patience = 30.0

  /// Wait for the answer. This belongs on a background queue.
  func ask(_ source: WorkSource, _ question: String) throws -> Data {
    let service = source.rawValue
    let programs = folders.map { "\($0)/\(source.program)" }
    guard let program = programs.first(where: FileManager.default.isExecutableFile) else {
      throw CommandError(
        "\(service) needs the command line tool \(source.program). Install it and sign in with \(source.signIn)."
      )
    }
    let process = Process()
    process.executableURL = URL(filePath: program)
    process.arguments = source.arguments(question)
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
      throw CommandError("\(service) did not answer in time")
    }
    guard process.terminationStatus == 0 else {
      throw CommandError(
        "\(service): " + reason.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
    }
    return answer
  }
}

extension WorkSource {
  fileprivate var program: String {
    switch self {
    case .github: "gh"
    case .jira: "acli"
    }
  }

  fileprivate var signIn: String {
    switch self {
    case .github: "gh auth login"
    case .jira: "acli jira auth login"
    }
  }

  fileprivate func arguments(_ question: String) -> [String] {
    switch self {
    case .github: ["api", "graphql", "-f", "query=" + question]
    case .jira:
      ["jira", "workitem", "search", "--paginate", "--json", "--fields", "key,summary,status"]
        + ["--jql", question]
    }
  }
}
