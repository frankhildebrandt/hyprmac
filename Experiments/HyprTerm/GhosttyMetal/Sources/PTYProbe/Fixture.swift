import Foundation
import Pattern
import VTSession

private func dimensions() throws -> String {
  var size = winsize()
  try checked(ioctl(STDIN_FILENO, TIOCGWINSZ, &size))
  return "\(size.ws_col)x\(size.ws_row)"
}

private func readKey() throws -> UInt8 {
  var key: UInt8 = 0
  guard read(STDIN_FILENO, &key, 1) == 1 else { throw Failure.closed }
  return key
}

func fixture() throws -> Int32 {
  var mode = termios()
  try checked(tcgetattr(STDIN_FILENO, &mode))
  cfmakeraw(&mode)
  try checked(tcsetattr(STDIN_FILENO, TCSANOW, &mode))
  let pattern = Pattern(pid: getpid())
  guard try dimensions() == "120x40" else { throw Failure.invalid }
  try writeAll(Data(pattern.ready.utf8), to: STDOUT_FILENO)
  guard try readKey() == UInt8(ascii: "a") else { throw Failure.invalid }
  try writeAll(pattern.before, to: STDOUT_FILENO)
  let key = try readKey()
  guard let boundary = Boundary.allCases.first(where: { $0.key == key }) else {
    throw Failure.invalid
  }
  try writeAll(pattern.after + boundary.prefix, to: STDOUT_FILENO)
  guard try readKey() == UInt8(ascii: "c") else { throw Failure.invalid }
  try writeAll(boundary.suffix, to: STDOUT_FILENO)
  let stream = try readKey()
  let paced = stream == UInt8(ascii: "l")
  guard paced || stream == UInt8(ascii: "k") else { throw Failure.invalid }
  try writeAll(Data("\u{1B}[3;9H".utf8), to: STDOUT_FILENO)
  for index in 2..<30 {
    try writeAll(Data(String(format: "[%02d]", index).utf8), to: STDOUT_FILENO)
    if paced { usleep(20_000) }
  }
  try writeAll(Data("\u{1B}[9;17H\u{1B}[6n".utf8), to: STDOUT_FILENO)
  for byte in "\u{1B}[9;17R".utf8 {
    guard try readKey() == byte else { throw Failure.invalid }
  }
  try writeAll(Data("\u{1B}[11;1HCPR OK".utf8), to: STDOUT_FILENO)
  var next = try readKey()
  if next == UInt8(ascii: "n") {
    try writeAll(Pattern.normal, to: STDOUT_FILENO)
    guard try readKey() == UInt8(ascii: "d") else { throw Failure.invalid }
    try writeAll(Data("\r\n\(try dimensions()) pid=\(getpid())".utf8), to: STDOUT_FILENO)
    next = try readKey()
  }
  guard next == UInt8(ascii: "q") else { throw Failure.invalid }
  return 17
}
