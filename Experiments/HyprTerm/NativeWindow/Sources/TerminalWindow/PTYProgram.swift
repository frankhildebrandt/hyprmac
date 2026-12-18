import Foundation
import NativePTY

public struct PTYProgram: Sendable {
  public let arguments: [String]
  public let environment: [String]
  public let directory: URL?
  let isFixture: Bool

  public static func shell(home: URL) -> Self {
    Self(
      arguments: ["/bin/zsh", "-f", "-i"],
      environment: [
        "HOME=\(home.path)", "SHELL=/bin/zsh", "LANG=en_US.UTF-8", "TERM=xterm-256color",
        "COLORTERM=truecolor", "PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin",
      ],
      directory: home, isFixture: false)
  }

  public static func fixture(_ binary: URL) -> Self {
    Self(
      arguments: [binary.path], environment: ["TERM=xterm-256color"],
      directory: nil, isFixture: true)
  }

  /// Prepare all storage in the parent, before forkpty.
  func start(size: winsize, master: inout Int32, pid: inout pid_t, failure: Int32) throws {
    let args = arguments.map { strdup($0) }
    let env = environment.map { strdup($0) }
    defer {
      for string in args { free(string) }
      for string in env { free(string) }
    }
    guard !args.contains(nil), !env.contains(nil) else { throw POSIXError(.ENOMEM) }
    let error = start_pty(args + [nil], env + [nil], directory?.path, size, &master, &pid, failure)
    guard error == 0 else { throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO) }
  }
}
