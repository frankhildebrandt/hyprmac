import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

private final class Store {}
private final class Page {
  let tab: UUID
  let store: Store

  init(tab: UUID, store: Store) {
    self.tab = tab
    self.store = store
  }
}

@Test @MainActor func onlyTheSelectedPageOfAThousandTabsIsMaterializedOnRestore() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  for n in 1...1000 { try session.open("https://example.com/\(n)", in: window) }
  var created: [UUID] = []
  let pool = PagePool(
    makeStore: { _ in Store() },
    makePage: { request, store in
      created.append(request.tab)
      return Page(tab: request.tab, store: store)
    })
  let state = try session.window(window)
  let page = try #require(pool.page(for: state))
  #expect(pool.page(for: state) === page)
  let selected = try #require(state.selection)
  #expect(created == [selected])
  #expect(pool.count == 1)
}

@Test @MainActor func profileStorageIsSharedAcrossWindowsAndIsolatedAcrossWorkspaces() throws {
  var session = BrowserSession()
  let first = try session.activate("Work")
  let second = try session.activate("Docs")
  try session.open("https://example.com", in: first)
  try session.open("https://example.com", in: second)
  var stores: [UUID] = []
  let pool = PagePool(
    makeStore: { profile in
      stores.append(profile)
      return Store()
    },
    makePage: {
      Page(tab: $0.tab, store: $1)
    })
  let work = try #require(pool.page(for: session.window(first)))
  let docs = try #require(pool.page(for: session.window(second)))
  #expect(work !== docs)
  #expect(work.store === docs.store)
  try session.createWorkspace("private")
  try session.switchWorkspace("private", in: first)
  try session.open("https://example.com", in: first)
  let personal = try #require(pool.page(for: session.window(first)))
  #expect(personal.store !== work.store)
  try session.switchWorkspace("default", in: first)
  #expect(try pool.page(for: session.window(first)) === work)
  #expect(stores == session.workspaces.map(\.id))
}

@Test @MainActor func onlyClosingATabOrWindowReleasesItsMaterializedPages() throws {
  var session = BrowserSession()
  let window = try session.activate("Work")
  try session.open("https://swift.org", in: window)
  let pool = PagePool(makeStore: { _ in Store() }, makePage: { Page(tab: $0.tab, store: $1) })
  weak var old: Page?
  old = try pool.page(for: session.window(window))
  try session.createWorkspace("other")
  try session.switchWorkspace("other", in: window)
  pool.discardClosed(in: session)
  #expect(old != nil)
  let second = try session.open("https://example.com", in: window)
  weak var current: Page?
  current = try pool.page(for: session.window(window))
  try session.closeTab(second, in: window)
  pool.discardClosed(in: session)
  #expect(current == nil)
  #expect(old != nil)
  try session.close(window)
  pool.discardClosed(in: session)
  #expect(old == nil)
  #expect(try pool.page(for: session.window(window)) == nil)
  #expect(pool.count == 0)
}

@Test @MainActor func aBlankTabDoesNotStartWebKitAndBecomesAPageOnlyWhenNavigated() throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let id = try session.open("about:blank", in: window)
  let pool = PagePool(makeStore: { _ in Store() }, makePage: { Page(tab: $0.tab, store: $1) })
  #expect(try pool.page(for: session.window(window)) == nil)
  #expect(pool.count == 0)
  try session.pageChanged(id, in: window, address: "example.com", title: "")
  #expect(try pool.page(for: session.window(window))?.tab == id)
  #expect(pool.count == 1)
}
