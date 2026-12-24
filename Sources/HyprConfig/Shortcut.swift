import Carbon
import Foundation
import HyprIPC

package struct Shortcut: Hashable, Sendable {
  package let key: UInt32
  package let modifiers: UInt32

  /// A bare key would take away typing. Only a window without any text may allow it.
  package init(_ value: String, allowsBareKey: Bool = false) throws {
    let keys: [Character: UInt32] = Dictionary(
      uniqueKeysWithValues:
        zip(
          "abcdefghijklmnopqrstuvwxyz0123456789",
          [
            0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7,
            16, 6, 29, 18, 19, 20, 21, 23, 22, 26, 28, 25,
          ]))
    let named: [String: UInt32] = [
      "return": 36, "tab": 48, "space": 49, "left": 123, "right": 124, "down": 125, "up": 126,
      "pageup": 116, "pagedown": 121,
    ]
    let flags = ["ctrl": controlKey, "alt": optionKey, "cmd": cmdKey, "shift": shiftKey]
    var parts = value.lowercased().components(separatedBy: "+").map { $0 == "option" ? "alt" : $0 }
    let last = parts.removeLast()
    guard let code = named[last] ?? (last.count == 1 ? keys[last.first!] : nil),
      Set(parts).count == parts.count, parts.allSatisfy({ flags[$0] != nil }),
      allowsBareKey || parts.contains(where: { ["ctrl", "alt", "cmd"].contains($0) })
    else { throw CommandError("Invalid shortcut " + value, reason: "Invalid shortcut") }
    key = code
    modifiers = parts.reduce(0) { $0 | UInt32(flags[$1]!) }
  }
}
