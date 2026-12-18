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
  guard try readKey() == UInt8(ascii: "q") else { throw Failure.invalid }
  return 17
}
