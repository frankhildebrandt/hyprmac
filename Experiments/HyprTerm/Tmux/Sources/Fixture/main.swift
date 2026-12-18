import Foundation

guard CommandLine.arguments.dropFirst() == ["--raw"], getenv("TMUX_PANE") != nil, isatty(0) == 1
else { exit(2) }
var mode = termios()
guard tcgetattr(0, &mode) == 0 else { exit(2) }
cfmakeraw(&mode)
guard tcsetattr(0, TCSANOW, &mode) == 0 else { exit(2) }

func send(_ text: String) throws {
  try FileHandle.standardOutput.write(contentsOf: Data(text.utf8))
}

let prefix = String(repeating: "0123456789", count: 6) + "abcdefg"
let flood = Data((1...10_000).map { prefix + String(format: "line-%05d!\r\n", $0) }.joined().utf8)
var size = winsize()
guard ioctl(0, TIOCGWINSZ, &size) == 0 else { exit(2) }
try send("READY-\(size.ws_col)x\(size.ws_row)")
var inputs = 0
var sequence = 0
var key: UInt8 = 0
while read(0, &key, 1) == 1 {
  switch UnicodeScalar(key) {
  case "t":
    try send("\u{1B}[?1049h\u{1B}[2J\u{1B}[HBEFORE")
    var tick = 0
    var offline = false
    while !FileManager.default.fileExists(atPath: "stop") {
      tick += 1
      if !offline && FileManager.default.fileExists(atPath: "offline") {
        offline = true
        try send("\u{1B}[HOFFLINE-Ω界-\(getpid())!\u{1B}[K")
      }
      let phase = offline ? "LIVE" : "START"
      try send("\u{1B}[3;1H\(phase)-\(tick)\u{1B}[K")
      usleep(10_000)
    }
    try send("\u{1B}[2J\u{1B}[HAFTER-Ω界-\(getpid())!\u{1B}[7;13H")
  case "k":
    inputs += 1
  case "?":
    guard ioctl(0, TIOCGWINSZ, &size) == 0 else { exit(2) }
    try send("\u{1B}[9;1H\(size.ws_col)x\(size.ws_row)-count=\(inputs)!")
  case "n":
    try send("\u{1B}[?1049l")
  case "f":
    try FileHandle.standardOutput.write(contentsOf: flood)
  case "q": exit(17)
  case "e":
    sequence += 1
    try send("ECHO-\(sequence)!\r\n")
  default: exit(3)
  }
}
