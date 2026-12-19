import Foundation
import NativePTY

public struct PTYProgram: Sendable {
  public let executable: String
  public let arguments: [String]
  public let environment: [String]
  public let directory: URL?
  enum Kind: Sendable { case shell, tool, fixture }
  let kind: Kind

  private static let systemPath = "/usr/bin:/bin:/usr/sbin:/sbin"
  private static let toolPath = "/opt/homebrew/bin:/usr/local/bin:\(systemPath)"

  public static func shell(home: URL) -> Self {
    shell(home: home, loginShell: accountShell() ?? "/bin/zsh")
  }

  /// Login shells use a leading dash in argv[0]. The PTY supplies interactive standard input.
  package static func shell(home: URL, loginShell path: String) -> Self {
    Self(
      executable: path, arguments: ["-" + URL(filePath: path).lastPathComponent],
      environment: environment(
        home: home, shell: path, searchPath: "/opt/homebrew/bin:\(systemPath)"),
      directory: home, kind: .shell)
  }

  private static func environment(home: URL, shell: String, searchPath: String) -> [String] {
    let user = NSUserName()
    return [
      "HOME=\(home.path)", "SHELL=\(shell)", "USER=\(user)", "LOGNAME=\(user)",
      "LANG=en_US.UTF-8", "TERM=xterm-256color", "COLORTERM=truecolor", "PATH=\(searchPath)",
    ]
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
      directory: nil, kind: .fixture)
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

extension PTYProgram {
  /// Resolve paths before fork. Arguments go directly to execve without shell expansion.
  public static func tool(_ tool: TerminalTool, home: URL) -> Self? {
    func resolve(_ path: String) -> URL {
      if path == "~" { return home }
      if path.hasPrefix("~/") { return home.appending(path: String(path.dropFirst(2))) }
      return URL(filePath: path)
    }
    let directory = tool.directory.map(resolve) ?? home
    guard
      (try? directory.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey])
        .isDirectory) == true
    else { return nil }
    let candidates =
      tool.program.contains("/")
      ? [resolve(tool.program)]
      : toolPath.split(separator: ":").map {
        URL(filePath: String($0)).appending(path: tool.program)
      }
    guard
      let path = candidates.first(where: { url in
        FileManager.default.isExecutableFile(atPath: url.path)
          && (try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isRegularFileKey])
            .isRegularFile) == true
      })?.path
    else { return nil }
    return Self(
      executable: path, arguments: [path] + tool.arguments,
      environment: environment(
        home: home, shell: accountShell() ?? "/bin/zsh", searchPath: toolPath),
      directory: directory, kind: .tool)
  }
}
