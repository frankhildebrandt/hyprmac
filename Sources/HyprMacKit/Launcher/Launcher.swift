import AppKit
import HyprConfig

/// The global search. It keeps the last windows it found so that their IDs can be activated.
@MainActor final class Launcher {
  private(set) var windows: [String: NativeWindow] = [:]
  private var apps: [LauncherEntry] = []
  private var search: LauncherSearch?
  private var panel: LauncherPanel?
  var isOpen: Bool { panel != nil }

  func toggle(in host: Host) {
    if isOpen { dismiss() } else { show(in: host) }
  }

  func dismiss() {
    search = nil
    let open = panel
    panel = nil
    open?.close()
  }

  /// Waits for all apps. Browser tabs have their own commands and are not part of the list.
  func list(in host: Host) -> [LauncherEntry] {
    let text = AppText(host.settings.language)
    remember(NativeWindow.scan(host.runningApps(), known: known(in: host), managed: managed(host)))
    return host.windowEntries(windows.values, text: text) + commands(in: host, text: text)
      + LauncherEntry.apps()
  }

  private func show(in host: Host) {
    let text = AppText(host.settings.language)
    let search = LauncherSearch()
    search.entries =
      host.windowEntries(known(in: host), text: text) + commands(in: host, text: text) + apps
    self.search = search
    panel = LauncherPanel(
      LauncherView(search: search, text: text) { [weak self, weak host] entry in
        self?.dismiss()
        if let entry { host?.perform(entry.steps) }
      }
    ) { [weak self] in self?.dismiss() }
    panel?.present()
    load(search, in: host, text: text)
  }

  /// Fill in slower sources while the user is already typing. A closed search ignores them.
  private func load(_ search: LauncherSearch, in host: Host, text: AppText) {
    let running = host.runningApps()
    let known = known(in: host)
    let managed = managed(host)
    Task {
      let found = await Task.detached {
        NativeWindow.scan(running, known: known, managed: managed)
      }.value
      remember(found)
      guard self.search === search else { return }
      search.replace(.window, with: host.windowEntries(found, text: text))
    }
    Task {
      apps = await Task.detached { LauncherEntry.apps() }.value
      if self.search === search { search.replace(.app, with: apps) }
    }
    Task {
      let browser = try? await BrowserTabs.read {
        try await Client.exchange($0, session: Paths.test)
      }
      guard self.search === search, let browser else { return }
      search.browserWindow = browser.window
      search.replace(.tab, with: browser.entries)
    }
  }

  private func commands(in host: Host, text: AppText) -> [LauncherEntry] {
    LauncherEntry.commands(
      menu: MenuActions.entries(
        desktop: host.desktop, enabled: host.enabled, trusted: AXIsProcessTrusted(),
        needsScreenAccess: host.streams.needsScreenAccess, loginEnabled: LoginItem.registered,
        excluding: host.excluded, text: text), settings: host.settings,
      focus: host.enabled ? host.desktop.current.focus : nil)
  }

  private func remember(_ found: [NativeWindow]) {
    windows = Dictionary(uniqueKeysWithValues: found.map { ($0.id, $0) })
  }

  private func known(in host: Host) -> [NativeWindow] {
    Array(windows.merging(host.native) { _, managed in managed }.values)
  }

  /// HyprMac removes closed windows itself only while tiling is active.
  private func managed(_ host: Host) -> Set<String> {
    host.enabled ? Set(host.native.keys) : []
  }
}
