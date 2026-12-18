import HyprBrowserKit
import SwiftUI

struct TabMenuItems: View {
  let scene: BrowserScene
  let tab: BrowserTab

  var body: some View {
    if tab.address != "about:blank" {
      if tab.pin?.scope != .workspace {
        Button {
          scene.setPinScope(.workspace, for: tab)
        } label: {
          if let owner = scene.origin(of: tab) {
            Label("Nur in „\(owner)“ anheften", systemImage: "pin")
          } else {
            Label("In diesem Profil anheften", systemImage: "pin")
          }
        }
      }
      if tab.pin?.scope != .window {
        Button {
          scene.setPinScope(.window, for: tab)
        } label: {
          Label("Im ganzen Fenster anheften", systemImage: "pin.circle")
        }
      }
      if tab.pin != nil {
        if tab.isWeb {
          Button("Pin bearbeiten …") { scene.editPin(tab) }
          Button("Startseite im normalen Tab öffnen") {
            scene.perform(.openPinStart, tab.id.uuidString)
          }
        }
        Button {
          scene.setPinScope(nil, for: tab)
        } label: {
          Label("Pin loslösen", systemImage: "pin.slash")
        }
      }
    }
    if tab.pin?.isUnloaded != true {
      Divider()
      Button(tab.pin == nil ? "Tab schließen" : "Pin entladen") {
        scene.perform(.closeTab, tab.id.uuidString)
      }
    }
  }
}

struct TabMenu: View {
  let scene: BrowserScene

  var body: some View {
    let tabs = scene.window.tabs
    let pins = tabs.prefix { $0.pin != nil }
    Menu {
      if !pins.isEmpty {
        Menu("Pins verwalten") {
          ForEach(pins, id: \.id) { tab in
            Menu(scene.tabTitle(tab)) { TabMenuItems(scene: scene, tab: tab) }
          }
        }
        Divider()
      }
      ForEach(tabs, id: \.id) { tab in
        Button {
          scene.perform(.select, tab.id.uuidString)
        } label: {
          Label(
            scene.tabTitle(tab),
            systemImage: tab.id == scene.window.selection ? "checkmark" : tab.symbol)
        }
      }
    } label: {
      Label(String(tabs.count), systemImage: "square.on.square")
    }
    .menuStyle(.borderlessButton).fixedSize().help("Tabs")
  }
}
