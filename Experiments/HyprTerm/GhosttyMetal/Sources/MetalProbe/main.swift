import Foundation
import VTSession

let args = CommandLine.arguments
do {
  switch args.dropFirst().first {
  case "watch" where args.count == 3:
    try watch(path: args[2])
  default:
    throw Failure.invalid
  }
} catch {
  FileHandle.standardError.write(Data("MetalProbe: \(error)\n".utf8))
  exit(1)
}
