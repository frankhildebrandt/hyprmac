import Foundation
import Pattern
import VTSession

let args = CommandLine.arguments
do {
  switch args.dropFirst().first {
  case "run" where args.count == 2:
    for boundary in Boundary.allCases {
      print(try runTrial(binary: URL(fileURLWithPath: args[0]), boundary: boundary))
    }
  case "watch" where args.count == 3:
    alarm(30)
    try watch(path: args[2])
  case "resume" where args.count == 5:
    guard let pid = pid_t(args[3]), pid > 0, let boundary = Boundary(rawValue: args[4]) else {
      throw Failure.invalid
    }
    alarm(30)
    let sample = try resume(path: args[2], pattern: Pattern(pid: pid), boundary: boundary)
    try writeAll(JSONEncoder().encode(sample), to: STDOUT_FILENO)
  default:
    throw Failure.invalid
  }
} catch {
  FileHandle.standardError.write(Data("MetalProbe: \(error)\n".utf8))
  exit(1)
}
