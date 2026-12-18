import Foundation
import VTSession

let args = CommandLine.arguments
do {
  switch args.dropFirst().first {
  case "benchmark":
    print(try benchmark(binary: URL(fileURLWithPath: args[0])))
  case "read" where args.count == 3:
    let client = try Client(path: args[2])
    try writeAll(Data(client.terminal.text().utf8), to: STDOUT_FILENO)
  case "watch" where args.count == 3: try watch(path: args[2])
  case "serve" where args.count == 3: exit(try serve(binary: args[0], path: args[2]))
  case "fixture" where isatty(STDIN_FILENO) == 1 && getenv("HYPRVT_FIXTURE") != nil:
    exit(try fixture())
  default: throw Failure.invalid
  }
} catch {
  FileHandle.standardError.write(Data("\(error)\n".utf8))
  exit(1)
}
