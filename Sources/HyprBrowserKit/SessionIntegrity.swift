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
          guard
            pins.contains(where: { $0.isWeb && $0.id == shared && $0.pin?.workspace != profile })
          else {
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
          guard ids.insert(tab.id).inserted else { throw invalid }
          if case .t3 = tab.content {
            _ = try ThreadLink.parse(tab.address)
            if let pin = tab.pin {
              guard pin.workspace == profile, pin.start.isEmpty, pin.name == nil, pin.icon == nil
              else {
                throw invalid
              }
            }
            continue
          }
          if let pin = tab.pin {
            try BrowserCommand.checkPinName(pin.name ?? "")
            try BrowserCommand.checkPinIcon(pin.icon ?? "")
            guard pin.workspace == profile, pin.start != "about:blank",
              try BrowserAddress.resolve(pin.start) == pin.start,
              let url = URL(string: tab.address), pin.allows(url),
              !pin.isUnloaded || tab.address == pin.start
            else { throw invalid }
          }
          guard try BrowserAddress.resolve(tab.address) == tab.address
          else { throw invalid }
        }
      }
    }
  }
}
