import AppKit
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import HyprT3
import WebKit

@MainActor final class BrowserWindows {
  private let environment: BrowserEnvironment
  private var previous: BrowserSession?
  private var panes: [UUID: BrowserPane] = [:]
  private lazy var pages: PagePool<WKWebsiteDataStore, WebKitPage> = PagePool(
    makeStore: environment.storage,
    makePage: { [unowned self] request, storage in
      WebKitPage(
        request: request, storage: storage, environment: self.environment,
        currentPin: { [weak self] in request.pin(in: self?.previous) }
      ) {
        [weak self] page, event in
        guard let self, self.pages[page.request.tab] === page else { return }
        self.didReceive?(event, page.request)
      }
    })
  var connections: T3Connections?
  var send: (([String], T3Desktop?) -> Void)?
  var didFocus: ((UUID) -> Void)?
  var didReceive: ((PageEvent, PageRequest) -> Void)?
  var current: UUID? { panes.first { $0.value.window.isKeyWindow }?.key }
  var activity: BrowserRuntime.Activity {
    let visible = panes.compactMap { id, pane in
      pane.window.isVisible && !pane.window.isMiniaturized && !NSApp.isHidden ? id : nil
    }
    let tiled = panes.compactMap { id, pane in pane.titleBarHidden ? id : nil }
    return (pages.count, visible, tiled)
  }

  func applyTiles(_ numbers: Set<Int>) {
    for pane in panes.values {
      pane.setTiled(numbers.contains(pane.window.windowNumber))
    }
  }

  init(environment: BrowserEnvironment) { self.environment = environment }

  func canPin(_ tab: BrowserTab) -> Bool {
    guard let page = pages[tab.id] else { return true }
    return page.failure == nil && page.load.canPin(tab.address, displayed: page.view.url)
  }

  func present(_ session: BrowserSession, settings: BrowserSettings, effect: BrowserEffect) throws {
    let plan = WindowPresentation(previous: previous, next: session, effect: effect)
    previous = session
    for id in plan.close { panes.removeValue(forKey: id)?.dispose() }
    pages.discardClosed(in: session)
    if case .navigate(let window, let tab) = effect,
      let selected = try session.window(window).tab(ifVisible: tab)
    {
      pages[tab]?.navigate(selected.address)
    }
    for id in plan.create + plan.update {
      let model = try session.window(id)
      let page = pages.page(for: model)
      if let pane = panes[id] {
        pane.scene.update(window: model, settings: settings, profiles: session.workspaces)
        pane.scene.page = page
        pane.refresh()
      } else {
        let scene = BrowserScene(window: model, settings: settings, profiles: session.workspaces) {
          [weak self] args, desktop in self?.send?(args, desktop)
        }
        scene.connections = connections
        scene.page = page
        let pane = BrowserPane(
          scene: scene, count: panes.count,
          saveFrame: environment.persistWebsiteData && model.name != nil)
        pane.didFocus = didFocus
        panes[id] = pane
        pane.window.orderFront(nil)
      }
    }
    if let id = plan.focus { panes[id]?.focus() }
    switch effect {
    case .closePrompt(let id, let request):
      if request != nil { panes[id]?.focus() }
      panes[id]?.scene.showClosePrompt(request)
    case .location(let id, let target):
      if target != nil { panes[id]?.focus() }
      panes[id]?.scene.showLocation(target)
    case .toggle(let id): panes[id]?.toggle()
    case .edit(let id, let operation):
      guard NSApp.isActive, id == current,
        NSApp.sendAction(operation.selector, to: nil, from: nil)
      else {
        throw CommandError("Editing operation unavailable")
      }
    case .native(let id, let action): try perform(action, in: id)
    case .quit: DispatchQueue.main.async { NSApp.terminate(nil) }
    default: break
    }
  }

  private func perform(_ action: BrowserCommand, in id: UUID) throws {
    guard let pane = panes[id] else { throw CommandError("No such browser window") }
    if action == .address {
      pane.focus()
      pane.scene.focusAddress()
      return
    }
    guard let page = pane.scene.page else { throw CommandError("No page selected") }
    try page.perform(action)
  }

  func showError(_ message: @escaping BrowserNotice) {
    guard let current else { return }
    panes[current]?.scene.notice = message
  }
}

extension EditOperation {
  fileprivate var selector: Selector {
    switch self {
    case .undo: Selector(("undo:"))
    case .redo: Selector(("redo:"))
    case .cut: #selector(NSText.cut(_:))
    case .copy: #selector(NSText.copy(_:))
    case .paste: #selector(NSText.paste(_:))
    case .selectAll: #selector(NSText.selectAll(_:))
    }
  }
}
