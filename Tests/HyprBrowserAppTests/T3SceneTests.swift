import Foundation
import HyprBrowserApp
import HyprBrowserKit
import Testing

private let link = "t3-thread://v2/environment/thread"

@Test @MainActor func T3NativeViewsNeverCreateAWebPage() throws {
  let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let browser = try BrowserController(store: BrowserStore(file: file))
  try browser.execute(["browser.window.activate", "Docs"])
  try browser.execute(["browser.t3.open", "Docs", "tab", link])
  let pool = PagePool(makeStore: { $0 }, makePage: { request, _ in request })
  #expect(pool.page(for: browser.session.windows[0]) == nil)
  for target in [Navigation.Target.main, .subframe, .newWindow] {
    #expect(Navigation.route(URL(string: link), target: target, isLink: true) == .cancel)
  }
}

@Test @MainActor func T3LocationOffersAnExplicitWindowAndNeverSubmitsBrokenLinks() {
  var session = BrowserSession()
  let window = session.newWindow()
  var commands: [[String]] = []
  let scene = BrowserScene(
    window: session.windows[0], settings: BrowserSettings(), profiles: session.workspaces
  ) {
    commands.append($0)
  }
  scene.showLocation(.new)
  scene.location?.input = link + "/bad"
  scene.submitLocation()
  #expect(commands.isEmpty)
  scene.location?.input = link
  scene.submitLocation(dedicated: true)
  scene.address = link
  scene.submitAddress()
  #expect(
    commands == [
      ["browser.t3.open", window.uuidString, "window", link],
      ["browser.t3.open", window.uuidString, "tab", link],
    ])
}
