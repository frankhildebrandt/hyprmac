import Foundation
import HyprIPC

extension BrowserSession {
  func status(current: UUID?, settings: BrowserSettings) -> Message {
    let profiles = workspaces.map { ["id": $0.id.uuidString, "name": $0.name] }
    let summaries: [Message] = windows.map { window in
      var fields: Message = [
        "id": window.id.uuidString, "open": window.isOpen, "workspace": window.workspace.uuidString,
        "view": settings.mode(for: window).rawValue,
        "count": window.tabs.count, "current": current == window.id,
      ]
      fields["name"] = window.name
      fields["selection"] = window.selection?.uuidString
      return fields
    }
    return ["windows": summaries, "workspaces": profiles]
  }
}

extension BrowserWindow {
  func listTabs(_ start: String, matching query: String = "") throws -> Message {
    let tabs = matching(query)
    guard let offset = Int(start), offset >= 0, offset <= tabs.count else {
      throw CommandError("Invalid tab offset")
    }
    let page = tabs.dropFirst(offset).prefix(20)
    let rows: [Message] = page.map { tab in
      var row: Message = [
        "id": tab.id.uuidString, "title": String(tab.title.prefix(512)),
        "address": tab.address, "selected": tab.id == selection,
      ]
      if let pin = tab.pin {
        var metadata: Message = [
          "scope": pin.scope.rawValue, "workspace": pin.workspace.uuidString,
          "start": pin.start, "unloaded": pin.isUnloaded,
        ]
        metadata["name"] = pin.name
        metadata["icon"] = pin.icon
        row["pin"] = metadata
      }
      return row
    }
    var message: Message = ["tabs": rows, "total": tabs.count]
    if page.endIndex < tabs.count { message["next"] = page.endIndex }
    return message
  }
}
