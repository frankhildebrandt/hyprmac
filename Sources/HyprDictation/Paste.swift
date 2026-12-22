import AppKit

/// Use the clipboard only if every original representation can be restored.
@MainActor package enum Paste {
  package static func deliver(
    _ text: String, on board: NSPasteboard, confirm: (() -> Bool)? = nil, send: () -> Bool
  ) async
    -> Bool
  {
    let count = board.changeCount
    var saved = [NSPasteboardItem]()
    var remaining = 16 * 1024 * 1024
    guard let items = board.pasteboardItems else { return false }
    for item in items {
      let copy = NSPasteboardItem()
      for type in item.types {
        guard let data = item.data(forType: type) else {
          // AppKit sometimes advertises a synthesized UTF-16 alias with no data.
          if type.rawValue == "public.utf16-external-plain-text", item.types.contains(.string) {
            continue
          }
          return false
        }
        guard data.count <= remaining,
          copy.setData(data, forType: type)
        else { return false }
        remaining -= data.count
      }
      saved.append(copy)
    }
    let dictation = NSPasteboardItem()
    guard dictation.setString(text, forType: .string),
      dictation.setData(Data(), forType: .init("org.nspasteboard.TransientType")),
      board.changeCount == count
    else { return false }
    board.clearContents()
    let written = board.writeObjects([dictation])
    let ours = board.changeCount
    let sent = written && send()
    var delivered = sent && confirm == nil
    if sent, let confirm {
      for delay in [40, 80, 120, 180, 240, 300] {
        do { try await Task.sleep(for: .milliseconds(delay)) } catch { break }
        guard board.changeCount == ours else { break }
        if confirm() {
          delivered = true
          break
        }
      }
    } else if sent {
      try? await Task.sleep(for: .milliseconds(300))
    }
    if board.changeCount == ours {
      board.clearContents()
      if !saved.isEmpty { board.writeObjects(saved) }
    }
    return delivered
  }
}
