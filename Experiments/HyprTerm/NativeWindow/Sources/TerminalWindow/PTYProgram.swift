import Foundation
import NativePTY

public struct PTYProgram: Sendable {
  public let executable: String
  public let arguments: [String]
  public let environment: [String]
  public let directory: URL?
  let isFixture: Bool

  public static func shell(home: URL) -> Self {
    shell(home: home, loginShell: accountShell() ?? "/bin/zsh")
  }

  /// Login shells use a leading dash in argv[0]. The PTY supplies interactive standard input.
  package static func shell(home: URL, loginShell path: String) -> Self {
    let user = NSUserName()
    return Self(
      executable: path, arguments: ["-" + URL(filePath: path).lastPathComponent],
      environment: [
        "HOME=\(home.path)", "SHELL=\(path)", "USER=\(user)", "LOGNAME=\(user)",
        "LANG=en_US.UTF-8", "TERM=xterm-256color",
        "COLORTERM=truecolor", "PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin",
      ],
      directory: home, isFixture: false)
  }

  /// Resolve the account before forking. A GUI process can inherit a stale SHELL.
  private static func accountShell() -> String? {
    var record = passwd()
    var result: UnsafeMutablePointer<passwd>?
    let size = max(16384, sysconf(_SC_GETPW_R_SIZE_MAX))
    var storage = [CChar](repeating: 0, count: size)
    return storage.withUnsafeMutableBufferPointer { buffer in
      guard let base = buffer.baseAddress,
        getpwuid_r(getuid(), &record, base, size, &result) == 0,
        result != nil, let path = record.pw_shell,
        let value = String(validatingCString: path), value.hasPrefix("/")
      else { return nil }
      return value
    }
  }

  public static func fixture(_ binary: URL) -> Self {
    Self(
      executable: binary.path, arguments: [binary.path], environment: ["TERM=xterm-256color"],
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
    let error = start_pty(
      executable, args + [nil], env + [nil], directory?.path, size, &master, &pid, failure)
    guard error == 0 else { throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO) }
  }
}
