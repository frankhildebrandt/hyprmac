/// One row of the global search. Its commands are the same ones that CLI and MCP offer.
struct LauncherEntry: Identifiable, Equatable {
  /// The order decides between equally good matches.
  enum Kind: String, CaseIterable {
    case window, action, tab, shortcut, workspace, command, app, web
    var priority: Int { Self.allCases.firstIndex(of: self)! }
  }

  let kind: Kind
  let title: String
  /// Another name that finds the entry but is not shown.
  var alias = ""
  var subtitle = ""
  var detail = ""
  var bundle: String?
  let steps: [[String]]
  var id: [[String]] { steps }

  var status: Object {
    var row: Object = ["kind": kind.rawValue, "title": title, "steps": steps]
    if !subtitle.isEmpty { row["subtitle"] = subtitle }
    if !detail.isEmpty { row["detail"] = detail }
    row["app"] = bundle
    return row
  }
}
