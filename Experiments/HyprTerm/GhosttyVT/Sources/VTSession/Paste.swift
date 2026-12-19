import Foundation
import Native

extension Terminal {
  /// Use Ghostty's text encoder without granting a program access to the system pasteboard.
  public func pasteBytes(_ text: String, allowLineBreaks: Bool) throws -> Data? {
    guard !text.isEmpty else { return Data() }
    let bracketed = try state().paste
    if !bracketed, !allowLineBreaks, text.utf8.contains(where: { $0 == 10 || $0 == 13 }) {
      return nil
    }
    var source = text.replacingOccurrences(of: "\r\n", with: "\n")
      .replacingOccurrences(of: "\r", with: "\n").utf8CString
    let size = source.count - 1
    var result = Data(count: size + (bracketed ? 12 : 0))
    var written = 0
    try source.withUnsafeMutableBufferPointer { input in
      try result.withUnsafeMutableBytes { output in
        try check(
          ghostty_paste_encode(
            input.baseAddress, size, bracketed, output.bindMemory(to: UInt8.self).baseAddress,
            output.count, &written))
      }
    }
    result.count = written
    return result
  }
}
