import Foundation
import HyprBrowserKit

package struct WindowPresentation {
  package let create: [UUID]
  package let close: [UUID]
  package let update: [UUID]
  package let focus: UUID?

  package init(previous: BrowserSession?, next: BrowserSession, effect: BrowserEffect) {
    let before = previous?.windows.filter(\.isOpen) ?? []
    let after = next.windows.filter(\.isOpen)
    let old = Set(before.map(\.id))
    let open = Set(after.map(\.id))
    create = after.map(\.id).filter { !old.contains($0) }
    close = before.map(\.id).filter { !open.contains($0) }
    let all = effect == .reloadConfig || previous?.workspaces != next.workspaces
    update = after.filter { old.contains($0.id) && (all || !before.contains($0)) }.map(\.id)
    if case .focus(let id) = effect, open.contains(id) {
      focus = id
    } else {
      focus = previous == nil ? create.last : nil
    }
  }
}
