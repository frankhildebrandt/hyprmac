import Foundation
import HyprBrowserControl

package struct NameEntry {
  package enum Subject { case window, workspace }
  let subject: Subject
  package var value: String
}

extension BrowserScene {
  package func beginNaming(_ subject: NameEntry.Subject) {
    location = nil
    pinEntry = nil
    nameEntry = NameEntry(subject: subject, value: subject == .window ? window.name ?? "" : "")
  }

  var proposedName: String? {
    guard let entry = nameEntry else { return nil }
    let name = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard (try? BrowserCommand.checkName(name)) != nil else { return nil }
    if entry.subject == .workspace, profiles.contains(where: { $0.name == name }) { return nil }
    return name
  }

  package func submitName() {
    guard let entry = nameEntry, let name = proposedName else { return }
    switch entry.subject {
    case .window: perform(.rename, name)
    case .workspace: perform(.createWorkspace, name)
    }
    nameEntry = nil
  }
}
