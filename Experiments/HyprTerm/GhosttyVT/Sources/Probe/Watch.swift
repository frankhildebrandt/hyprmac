import Foundation
import VTSession

func watch(path: String) throws {
  let client = try Client(path: path)
  try client.awaitText("120x40 READY")
  let report = try client.terminal.text()
  guard report.hasPrefix("pid="), let pid = report.dropFirst(4).split(separator: " ").first else {
    throw Failure.invalid
  }
  try client.send(UInt8(ascii: "a"))
  try client.awaitText("BEFORE")
  try writeAll(Data(pid.utf8), to: STDOUT_FILENO)
  close(STDOUT_FILENO)
  while true { try client.receive() }
}
