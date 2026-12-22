import Foundation

extension LocalModels {
  /// Only the selected tool gets this private file. The result is never read from a console log.
  package func transcribe(
    _ wave: Data, for profile: VoiceProfile, timeout: Duration = .seconds(90)
  ) async throws -> String {
    let files = FileManager.default
    let folder = files.temporaryDirectory.appending(path: "HyprVoice-" + UUID().uuidString)
    let input = folder.appending(path: "audio.wav")
    let result = folder.appending(path: "result.txt")
    let tool = try tool(for: profile.model)
    let args = try arguments(for: profile, input: input, result: result)
    try files.createDirectory(
      at: folder, withIntermediateDirectories: false,
      attributes: [.posixPermissions: 0o700])
    defer { try? files.removeItem(at: folder) }
    try wave.write(to: input, options: .withoutOverwriting)
    try await run(tool, args, folder, timeout)
    return try readText(result)
  }

  private func run(_ tool: String, _ args: [String], _ directory: URL, _ timeout: Duration)
    async throws
  {
    let task = Process()
    task.executableURL = URL(filePath: tool)
    task.arguments = args
    task.currentDirectoryURL = directory
    task.environment = [
      "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin",
      "HOME": NSHomeDirectory(), "LANG": "en_US.UTF-8",
      "HF_HUB_OFFLINE": "1", "HF_HUB_DISABLE_TELEMETRY": "1",
    ]
    task.standardInput = FileHandle.nullDevice
    task.standardOutput = FileHandle.nullDevice
    task.standardError = FileHandle.nullDevice
    let (exit, status) = AsyncStream<Int32>.makeStream()
    task.terminationHandler = { process in
      status.yield(process.terminationStatus)
      status.finish()
    }
    try Task.checkCancellation()
    try task.run()
    let deadline = Task {
      try await Task.sleep(for: timeout)
      status.finish()
    }
    defer { deadline.cancel() }
    var iterator = exit.makeAsyncIterator()
    guard let code = await iterator.next() else {
      if task.isRunning {
        kill(task.processIdentifier, SIGKILL)
        await withCheckedContinuation { wait in
          DispatchQueue.global().async {
            task.waitUntilExit()
            wait.resume()
          }
        }
      }
      try Task.checkCancellation()
      throw VoiceFailure.timeout
    }
    try Task.checkCancellation()
    guard code == 0 else { throw VoiceFailure.recognizer }
  }

  private func readText(_ result: URL) throws -> String {
    let fd = open(result.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { throw VoiceFailure.recognizer }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_size <= 131_072, let data = try file.read(upToCount: 131_073),
      data.count <= 131_072, let text = String(data: data, encoding: .utf8)
    else { throw VoiceFailure.recognizer }
    return text
  }
}
