import HyprBrowserKit
import SwiftUI

struct Sidebar: View {
  @Bindable var scene: BrowserScene
  @FocusState private var searching: Bool

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 2) {
        if scene.tiled && scene.settings.sidebarWidth >= 190 { WindowGrip(scene: scene) }
        HistoryControls(scene: scene)
        Spacer(minLength: 0)
        ModeMenu(scene: scene)
        IconButton(title: scene.text("New Tab"), icon: "plus") {
          scene.perform(.showLocation, "new")
        }
      }
      .padding(.horizontal, 10)
      AddressField(scene: scene).padding(.horizontal, 10)
      HStack(spacing: 6) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Tabs durchsuchen", text: $scene.search)
          .textFieldStyle(.plain).focused($searching).font(.callout)
          .onChange(of: searching) { _, new in scene.searching = new }
          .onSubmit {
            if let tab = scene.matches.first { scene.perform(.select, tab.id.uuidString) }
            searching = false
          }
        if scene.search.isEmpty {
          Text(String(scene.window.tabs.count)).monospacedDigit().foregroundStyle(.secondary)
        } else {
          Button {
            scene.search = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }
          .buttonStyle(.plain).help("Suche löschen")
        }
      }
      .font(.caption)
      .padding(.horizontal, 16)
      .padding(.top, 5)
      TabStrip(scene: scene, horizontal: false)
      Divider()
      HStack {
        if scene.tiled && scene.settings.sidebarWidth < 190 { WindowGrip(scene: scene) }
        ProfileMenu(scene: scene)
        Spacer(minLength: 0)
        if scene.mode == .content {
          IconButton(title: "Seitenleiste anheften", icon: "pin") {
            scene.perform(.viewMode, "vertical")
          }
        } else {
          IconButton(title: "Seitenleiste ausblenden", icon: "sidebar.left") {
            scene.perform(.viewMode, "content")
          }
        }
      }
      .padding(.horizontal, 12)
    }
    .padding(.vertical, 10)
    .frame(width: CGFloat(scene.settings.sidebarWidth))
    .frame(maxHeight: .infinity)
    .background(.regularMaterial)
  }
}

struct ProfileMenu: View {
  let scene: BrowserScene

  var body: some View {
    Menu {
      ForEach(scene.profiles, id: \.id) { profile in
        Button {
          scene.perform(.switchWorkspace, profile.id.uuidString)
        } label: {
          if profile.id == scene.window.workspace {
            Label(profile.name, systemImage: "checkmark")
          } else {
            Text(profile.name)
          }
        }
      }
      Divider()
      Button("Neuer Workspace …") { scene.beginNaming(.workspace) }
      if scene.connections?.profiles[scene.window.workspace] != nil {
        Button("T3 im aktuellen Profil trennen") { scene.perform(.disconnectT3) }
      }
    } label: {
      Label(
        scene.profiles.first { $0.id == scene.window.workspace }?.name ?? "",
        systemImage: "square.stack.3d.up"
      ).lineLimit(1)
    }
    .menuStyle(.borderlessButton).frame(maxWidth: 150)
    .help("Workspace wechseln")
  }
}
