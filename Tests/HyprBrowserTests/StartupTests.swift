import Foundation
import HyprBrowserKit
import HyprIPC
import Testing

@Test func startupOpensOnlyAutostartWindowsAndExplicitActivationUsesConfiguredProfiles() throws {
  try withConfig(
    """
    workspace("work")
    window("Development", {workspace="work",autostart=true})
    window("Docs", {workspace="work"})
    """
  ) { url in
    try withDatabase { file in
      let browser = try BrowserController(store: BrowserStore(file: file))
      try browser.start(settings: BrowserSettings.read(url))
      let profile = try #require(browser.session.workspaces.first { $0.name == "work" }?.id)
      #expect(browser.session.windows.filter(\.isOpen).map(\.name) == ["Development"])
      try browser.execute(["browser.window.activate", "Docs"])
      #expect(browser.session.windows.map(\.workspace) == [profile, profile])
    }
  }
}

@Test func aNormalFirstLaunchOffersOneUnnamedWindowAndNeverCreatesStartupTabs() throws {
  try withDatabase { file in
    let browser = try BrowserController(store: BrowserStore(file: file))
    try browser.start(settings: BrowserSettings())
    let window = try #require(browser.session.windows.first)
    #expect(window.name == nil)
    #expect(window.tabs.isEmpty)
    let restarted = try BrowserController(store: BrowserStore(file: file))
    try restarted.start(settings: BrowserSettings())
    #expect(restarted.session.windows == [window])
  }
}

@Test func autostartAndRestoreControlDifferentThingsAcrossRealDatabaseReopens() throws {
  try withConfig(
    """
    workspace("work")
    window("Keep", {workspace="work",autostart=true})
    window("Reset", {workspace="work",autostart=true,restore=false})
    window("OnDemand")
    """
  ) { url in
    try withDatabase { file in
      let config = try BrowserSettings.read(url)
      let first = try BrowserController(store: BrowserStore(file: file))
      try first.start(settings: config)
      try first.execute(["browser.window.activate", "OnDemand"])
      for name in ["Keep", "Reset", "OnDemand"] {
        try first.execute(["browser.workspace.switch", name, "default"])
        try first.execute(["browser.tab.open", name, "swift.org"])
      }
      let reopened = try BrowserController(store: BrowserStore(file: file))
      try reopened.start(settings: config)
      let windows = reopened.session.windows
      #expect(windows.map(\.id) == first.session.windows.map(\.id))
      #expect(windows.map(\.isOpen) == [true, true, false])
      #expect(windows[0].selection == first.session.windows[0].selection)
      #expect(windows[1].workspace == reopened.session.workspaces[1].id)
      #expect(windows[1].tabs.isEmpty)
      try reopened.execute(["browser.window.activate", "OnDemand"])
      #expect(reopened.session.windows[2].tabs.count == 1)
    }
  }
}

@Test func liveReloadAppliesNewProfilesAndKeepsExistingTabsAndLastGoodBindings() throws {
  try withConfig(
    """
    window("Keep", {autostart=true})
    bind("cmd+t", "browser.tab.new", "current")
    """
  ) { url in
    try withDatabase { file in
      let browser = try BrowserController(store: BrowserStore(file: file))
      try browser.start(settings: BrowserSettings.read(url))
      try browser.execute(["browser.tab.open", "Keep", "swift.org"])
      let open = browser.session.windows
      let replacement = """
        workspace("work")
        window("Keep", {workspace="work",autostart=false,restore=false,mode="minimal"})
        window("Other", {autostart=true})
        bind("cmd+l", "browser.address", "current")
        """
      try replacement.write(to: url, atomically: true, encoding: .utf8)
      try browser.reload(from: url)
      #expect(browser.session.windows == open)
      #expect(browser.settings.windows.first?.mode == .minimal)
      #expect(browser.session.workspaces.last?.name == "work")
      let valid = browser.settings
      try "window('Bad', {aaa=true})".write(to: url, atomically: true, encoding: .utf8)
      #expect(throws: CommandError.self) { try browser.reload(from: url) }
      #expect(browser.settings == valid)
      #expect(browser.session.windows == open)
    }
  }
}

@Test func aBusyGlobalKeyIsRejectedBeforePersistingAnyReloadChanges() throws {
  try withConfig(
    """
    workspace("new")
    bind({global="cmd+ctrl+alt+1"}, "browser.window.activate", "Docs")
    """
  ) { url in
    try withDatabase { file in
      let browser = try BrowserController(store: BrowserStore(file: file))
      try browser.start(settings: BrowserSettings())
      let before = browser.session
      #expect(throws: CommandError.self) {
        try browser.reload(from: url) { bindings in
          #expect(bindings.count == 1)
          throw CommandError("Key already in use")
        }
      }
      #expect(browser.settings == BrowserSettings())
      #expect(browser.session == before)
      #expect(try BrowserStore(file: file).session == before)
    }
  }
}

@Test func aDatabaseFailureRestoresThePreviousGlobalBindings() throws {
  try withConfig(
    """
    workspace("new")
    bind({global="cmd+ctrl+alt+1"}, "browser.window.activate", "Docs")
    """
  ) { url in
    try withDatabase { file in
      let browser = try BrowserController(store: BrowserStore(file: file))
      try browser.start(settings: BrowserSettings())
      try execute(
        """
        CREATE TRIGGER reject_config BEFORE INSERT ON records
        BEGIN SELECT RAISE(ABORT,'write failure'); END
        """, on: file)
      var registrations: [Int] = []
      #expect(throws: CommandError.self) {
        try browser.reload(from: url) { bindings in registrations.append(bindings.count) }
      }
      #expect(registrations == [1, 0])
      #expect(browser.settings == BrowserSettings())
    }
  }
}

@Test func launchForAnExplicitShortcutAvoidsAnExtraBlankOrAutostartWindow() throws {
  try withConfig(
    """
    workspace("work")
    window("Development", {workspace="work", autostart=true})
    window("Docs", {workspace="work"})
    """
  ) { url in
    try withDatabase { file in
      let browser = try BrowserController(store: BrowserStore(file: file))
      try browser.start(settings: BrowserSettings.read(url), waitingForActivation: true)
      #expect(browser.session.windows.isEmpty)
      try browser.execute(["browser.window.activate", "Docs"])
      #expect(browser.session.windows.map(\.name) == ["Docs"])
    }
  }
}
