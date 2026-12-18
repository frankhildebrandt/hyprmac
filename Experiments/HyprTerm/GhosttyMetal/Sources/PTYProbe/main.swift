import Foundation
import VTSession

let args = CommandLine.arguments
do {
  switch args.dropFirst().first {
  case "serve" where args.count == 3:
    exit(try serve(binary: args[0], path: args[2]))
  case "fixture" where isatty(STDIN_FILENO) == 1 && getenv("HYPRVT_FIXTURE") != nil:
    exit(try fixture())
  default:
    throw Failure.invalid
  }
} catch {
  FileHandle.standardError.write(Data("PTYProbe: \(error)\n".utf8))
  exit(1)
}
