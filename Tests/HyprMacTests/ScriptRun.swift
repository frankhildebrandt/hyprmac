import Foundation

let project = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
  .deletingLastPathComponent()

/// Run a program to its end. Its errors only belong to the output when a test asks for them.
func run(
  _ executable: String, _ arguments: [String], in directory: URL = project,
  environment: [String: String]? = nil, capturesErrors: Bool = false
) throws -> (status: Int32, output: Data) {
  let process = Process()
  process.executableURL = URL(filePath: executable)
  process.arguments = arguments
  process.currentDirectoryURL = directory
  if let environment { process.environment = environment }
  let pipe = Pipe()
  process.standardOutput = pipe
  if capturesErrors { process.standardError = pipe }
  try process.run()
  let output = pipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return (process.terminationStatus, output)
}
