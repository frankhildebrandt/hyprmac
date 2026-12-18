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
            Label(scene.text("Pin Only in “%@”", owner), systemImage: "pin")
          } else {
            Label(scene.text("Pin in This Profile"), systemImage: "pin")
          }
        }
      }
      if tab.pin?.scope != .window {
        Button {
          scene.setPinScope(.window, for: tab)
        } label: {
          Label(scene.text("Pin Across All Profiles in This Window"), systemImage: "pin.circle")
        }
      }
      if tab.pin != nil {
        if tab.isWeb {
          Button(scene.text("Edit Pinned Tab…")) { scene.editPin(tab) }
          Button(scene.text("Open Start Page in a Regular Tab")) {
            scene.perform(.openPinStart, tab.id.uuidString)
          }
        }
        Button {
          scene.setPinScope(nil, for: tab)
        } label: {
          Label(scene.text("Unpin Tab"), systemImage: "pin.slash")
        }
      }
    }
    if tab.pin?.isUnloaded != true {
      Divider()
      Button(tab.closeLabel(scene.text)) {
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
        Menu(scene.text("Manage Pinned Tabs")) {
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
    .menuStyle(.borderlessButton).fixedSize().help(scene.text("Tabs")).accessibilityLabel(
      scene.text("Tabs"))
  }
}
