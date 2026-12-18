import Foundation
import VTSession

private func dimensions() throws -> String {
  var size = winsize()
  try checked(ioctl(STDIN_FILENO, TIOCGWINSZ, &size))
  return "\(size.ws_col)x\(size.ws_row)"
}

private func emit(_ text: String) throws {
  try writeAll(Data(text.utf8), to: STDOUT_FILENO)
}

func fixture() throws -> Int32 {
  var mode = termios()
  try checked(tcgetattr(STDIN_FILENO, &mode))
  cfmakeraw(&mode)
  try checked(tcsetattr(STDIN_FILENO, TCSANOW, &mode))
  var key: UInt8 = 0
  let prefix = String(repeating: "x", count: 72)
  let flood = Data((0..<10000).map { prefix + String(format: "[%04d]\r\n", $0) }.joined().utf8)
  try emit("pid=\(getpid()) \(try dimensions()) READY")
  let normal = "\u{1B}[?1049l\u{1B}[?25h\u{1B}[?2004l\r\n"
  var counter = 0
  var running = false
  while true {
    if running {
      var input = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
      if try checked(poll(&input, 1, 25)) == 0 {
        let frame =
          "\u{1B}[HAFTER 界 pid=\(getpid()) \(DispatchTime.now().uptimeNanoseconds)\u{1B}[9;17H"
        try emit(frame)
        continue
      }
    }
    guard read(STDIN_FILENO, &key, 1) == 1 else { return 1 }
    running = false
    switch key {
    case UInt8(ascii: "a"):
      running = true
      try emit("\u{1B}[?1049h\u{1B}[?25l\u{1B}[?2004h\u{1B}[HBEFORE")
    case UInt8(ascii: "m"):
      try emit("\u{1B}[HFULL 界 pid=\(getpid())\u{1B}[K\u{1B}[9;17H")
    case UInt8(ascii: "n"):
      try emit(normal + "NORMAL")
    case UInt8(ascii: "s"):
      try emit(normal)
      for i in 0..<100 {
        try emit("row-\(i)\r\n")
        usleep(4000)
      }
      try emit("END")
    case UInt8(ascii: "e"):
      counter += 1
      try emit("\r\n[E\(counter)]")
    case UInt8(ascii: "f"):
      try writeAll(flood, to: STDOUT_FILENO)
    case UInt8(ascii: "d"):
      try emit("\r\n\(try dimensions())")
    case UInt8(ascii: "r"):
      try emit("\u{1B}[9;17H\u{1B}[6n")
      for byte in "\u{1B}[9;17R".utf8 {
        guard read(STDIN_FILENO, &key, 1) == 1, key == byte else { throw Failure.invalid }
      }
      try emit("CPR OK")
    case UInt8(ascii: "q"):
      return 17
    default:
      throw Failure.invalid
    }
  }
}
