import Foundation
import HyprBrowserControl
import HyprIPC

extension BrowserSession {
  func checkIntegrity() throws {
    let invalid = CommandError("Inconsistent browser session")
    let profiles = Set(workspaces.map(\.id))
    guard workspaces.first?.name == "default", profiles.count == workspaces.count,
      Set(workspaces.map(\.name)).count == workspaces.count
    else { throw invalid }
    for profile in workspaces { try BrowserCommand.checkName(profile.name) }

    var ids = profiles
    var names = Set<String>()
    for window in windows {
      guard ids.insert(window.id).inserted, profiles.contains(window.workspace),
        window.isOpen || window.name != nil
      else { throw invalid }
      if let name = window.name {
        try BrowserCommand.checkName(name)
        guard names.insert(name).inserted else { throw invalid }
      }
      for (profile, group) in window.groups {
        guard profiles.contains(profile),
          group.tabs.isEmpty
            ? group.selection == nil
            : group.tabs.contains(where: {
              $0.id == group.selection
            })
        else { throw invalid }
        for tab in group.tabs {
          guard ids.insert(tab.id).inserted,
            try BrowserAddress.resolve(tab.address) == tab.address
          else { throw invalid }
        }
      }
    }
  }
}
