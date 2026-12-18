import Foundation
import HyprBrowserControl
import HyprBrowserKit

package struct PageRequest: Equatable, Sendable {
  package let window: UUID
  package let tab: UUID
  package let workspace: UUID
  package let address: String

  /// A page can outlive a change of profile, scope or pin state.
  package func pin(in session: BrowserSession?) -> BrowserPin? {
    try? session?.window(window).pin(for: tab, ownedBy: workspace)
  }
}

@MainActor package final class PagePool<Storage, Page> {
  private let makeStore: @MainActor (UUID) -> Storage
  private let makePage: @MainActor (PageRequest, Storage) -> Page
  private var stores: [UUID: Storage] = [:]
  private var pages: [UUID: Page] = [:]
  subscript(id: UUID) -> Page? { pages[id] }
  package var count: Int { pages.count }

  package init(
    makeStore: @escaping @MainActor (UUID) -> Storage,
    makePage: @escaping @MainActor (PageRequest, Storage) -> Page
  ) {
    self.makeStore = makeStore
    self.makePage = makePage
  }

  package func discardClosed(in session: BrowserSession) {
    guard !pages.isEmpty else { return }
    let live = Set(session.windows.filter(\.isOpen).flatMap(\.retainedTabIDs))
    pages = pages.filter { live.contains($0.key) }
  }

  package func page(for window: BrowserWindow) -> Page? {
    guard window.isOpen, let tab = window.tabs.first(where: { $0.id == window.selection }) else {
      return nil
    }
    if !tab.isWeb || tab.address == "about:blank" || BrowserAddress.containsThreadLink(tab.address)
    {
      pages[tab.id] = nil
      return nil
    }
    if let page = pages[tab.id] { return page }
    let workspace = tab.pin?.workspace ?? window.workspace
    let request = PageRequest(
      window: window.id, tab: tab.id, workspace: workspace, address: tab.address)
    let storage = stores[workspace] ?? makeStore(workspace)
    stores[workspace] = storage
    let page = makePage(request, storage)
    pages[tab.id] = page
    return page
  }
}
