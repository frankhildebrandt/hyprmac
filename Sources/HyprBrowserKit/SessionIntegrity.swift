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
      let pins = window.windowPins.filter { $0.pin?.isUnloaded == false }
      for (profile, group) in window.groups {
        if let shared = group.sharedSelection {
          guard pins.contains(where: { $0.id == shared && $0.pin?.workspace != profile }) else {
            throw invalid
          }
        }
        guard profiles.contains(profile) else { throw invalid }
        if let selected = group.selection {
          guard group.tabs.contains(where: { $0.id == selected && $0.pin?.isUnloaded != true })
          else { throw invalid }
        } else if group.tabs.contains(where: { $0.pin == nil }) {
          throw invalid
        }
        for tab in group.tabs {
          if let pin = tab.pin, pin.workspace != profile { throw invalid }
          guard ids.insert(tab.id).inserted,
            try BrowserAddress.resolve(tab.address) == tab.address
          else { throw invalid }
        }
      }
    }
  }
}
