import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprConfig
import HyprT3
import Observation

@MainActor @Observable package final class BrowserScene {
  private(set) var window: BrowserWindow
  private(set) var settings: BrowserSettings
  private(set) var profiles: [BrowserWorkspace]
  private let bundle: Bundle
  var text: AppText { AppText(settings.language, bundle: bundle) }
  private let send: ([String], T3Desktop?) -> Void
  var tiled = false
  package var address = "" {
    didSet { if editing { connections?.pendingNavigation[window.id] = nil } }
  }
  package var editing = false {
    didSet { if oldValue && !editing { hideIfIdle() } }
  }
  var connections: T3Connections?
  var page: WebKitPage?
  var notice: BrowserNotice?
  package var nameEntry: NameEntry?
  package var pinEntry: PinEntry?
  package var location: LocationEntry? {
    didSet {
      if location?.input != oldValue?.input { connections?.pendingNavigation[window.id] = nil }
      if location?.threadsOnly == true && oldValue?.threadsOnly != true { refreshThreads() }
    }
  }
  package private(set) var closeRequest: CloseRequest?
  var addressFocus = 0
  @ObservationIgnored private var hoverTask: Task<Void, Never>?
  var searching = false {
    didSet { if oldValue && !searching { hideIfIdle() } }
  }
  private var hovering = false
  private var overlay = false

  private func hideIfIdle() {
    if !hovering && !editing && !searching && overlay { hoverEdge(false) }
  }

  package func hoverEdge(_ inside: Bool) {
    hovering = inside
    hoverTask?.cancel()
    guard mode == .content, inside != overlay else { return }
    hoverTask = Task { [weak self] in
      do { try await Task.sleep(for: .milliseconds(inside ? 150 : 300)) } catch { return }
      guard let self, self.mode == .content,
        inside || (!self.editing && !self.searching)
      else { return }
      self.overlay = inside
    }
  }
  package var search = ""
  package var matches: [BrowserTab] { window.matching(search) }
  package var mode: BrowserMode { settings.mode(for: window) }
  package var sidebarVisible: Bool { mode == .vertical || (mode == .content && overlay) }

  package func focusAddress() {
    location = nil
    pinEntry = nil
    hoverTask?.cancel()
    if mode == .content { overlay = true }
    editing = true
    addressFocus += 1
  }

  package func showClosePrompt(_ request: CloseRequest?) {
    if let request {
      guard request.matches(window) else { return }
      location = nil
      nameEntry = nil
      pinEntry = nil
      editing = false
    }
    closeRequest = request
  }

  package func answerClose(discard: Bool) {
    guard let request = closeRequest else { return }
    perform(.resolveClose, request.id.uuidString, discard ? "discard" : "cancel")
  }

  package convenience init(
    window: BrowserWindow, settings: BrowserSettings, profiles: [BrowserWorkspace],
    bundle: Bundle = .main, send: @escaping ([String]) -> Void
  ) {
    self.init(window: window, settings: settings, profiles: profiles, bundle: bundle) {
      args, _ in send(args)
    }
  }

  init(
    window: BrowserWindow, settings: BrowserSettings, profiles: [BrowserWorkspace],
    bundle: Bundle = .main, send: @escaping ([String], T3Desktop?) -> Void
  ) {
    self.window = window
    self.settings = settings
    self.profiles = profiles
    self.bundle = bundle
    self.send = send
    address = displayedAddress
  }

  var selected: BrowserTab? { window.selectedTab }

  var displayedAddress: String {
    guard let address = selected?.address, address != "about:blank" else { return "" }
    return address
  }

  package func update(
    window: BrowserWindow, settings: BrowserSettings, profiles: [BrowserWorkspace]
  ) {
    if closeRequest?.matches(window) == false { closeRequest = nil }
    if mode != settings.mode(for: window) {
      hoverTask?.cancel()
      hovering = false
      overlay = false
      search = ""
      searching = false
      editing = false
    }
    let profileChanged = self.window.workspace != window.workspace
    let selectionChanged = self.window.selection != window.selection
    if !search.isEmpty {
      if profileChanged || window.tabs.count > self.window.tabs.count
        || (selectionChanged && !window.matching(search).contains { $0.id == window.selection })
      {
        search = ""
      }
    }
    if selectionChanged || profileChanged {
      editing = false
      location = nil
      pinEntry = nil
    }
    if let entry = pinEntry, let pin = entry.tab.pin,
      window.pin(for: entry.tab.id, ownedBy: pin.workspace) != pin
    {
      pinEntry = nil
    }
    let suggestedTab = location?.selection.flatMap { self.window.tab(ifVisible: $0) }
    self.window = window
    self.settings = settings
    self.profiles = profiles
    if let suggestedTab, !locationMatches.contains(where: { $0.id == suggestedTab.id }) {
      location = nil
    }
    if !editing { address = displayedAddress }
  }

  func perform(_ command: BrowserCommand, _ values: String..., verified desktop: T3Desktop? = nil) {
    let target = command.action.fields.first == "window" ? [window.id.uuidString] : []
    send([command.rawValue] + target + values, desktop)
  }

  package func submitAddress() {
    editing = false
    let input = address.trimmingCharacters(in: .whitespacesAndNewlines)
    if T3WebThread(link: input) != nil {
      perform(.openWebT3, "current", input)
    } else if SearchEngine.localThreadInput(input) != nil {
      perform(.openLocation, "current", input)
    } else if (try? ThreadLink.parse(input)) != nil {
      perform(.openT3, "tab", input)
    } else if SearchEngine.isThreadInput(input) {
      notice = { $0("Could not open the T3 link. Check the environment and thread ID.") }
    } else {
      perform(.navigate, input)
    }
  }
}
