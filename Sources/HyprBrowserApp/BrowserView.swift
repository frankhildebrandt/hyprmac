import SwiftUI

struct BrowserView: View {
  let scene: BrowserScene

  var body: some View {
    HStack(spacing: 0) {
      if scene.mode == .vertical {
        Sidebar(scene: scene)
        Divider()
      }
      VStack(spacing: 0) {
        if scene.mode == .horizontal || scene.mode == .minimal {
          TopBar(scene: scene)
          Divider()
        }
        PageContent(scene: scene)
      }
    }
    .overlay(alignment: .leading) {
      if scene.mode == .content { edge }
    }
    .overlay(alignment: .top) { NameEditor(scene: scene) }
    .overlay {
      if let entry = scene.location { LocationBar(scene: scene, entry: entry) }
    }
    .disabled(scene.closeRequest != nil)
    .overlay {
      if let request = scene.closeRequest {
        ClosePrompt(scene: scene, request: request)
      }
    }
    .overlay(alignment: .bottom) {
      if let message = scene.notice {
        HStack {
          Text(message).lineLimit(3)
          IconButton(title: "Schließen", icon: "xmark") { scene.notice = nil }
        }
        .padding(8)
        .background(.thickMaterial, in: .rect(cornerRadius: 12))
        .padding(12)
      } else if let page = scene.page, page.showPinNotice, let message = scene.pinNavigationHint,
        scene.closeRequest == nil
      {
        HStack {
          VStack(alignment: .leading, spacing: 6) {
            Text(message).fixedSize(horizontal: false, vertical: true)
            Button("Startseite im normalen Tab öffnen") { scene.openPinStart() }
          }
          IconButton(title: "Schließen", icon: "xmark") { page.showPinNotice = false }
        }
        .padding(12)
        .frame(maxWidth: 480)
        .background(.thickMaterial, in: .rect(cornerRadius: 12))
        .padding(12)
      }
    }
    .ignoresSafeArea(.container, edges: scene.tiled ? .top : [])
  }

  private var edge: some View {
    ZStack(alignment: .leading) {
      Color.clear.frame(width: 5)
      if scene.sidebarVisible {
        Sidebar(scene: scene)
          .shadow(color: .black.opacity(0.14), radius: 12)
          .transition(.move(edge: .leading))
      }
    }
    .contentShape(Rectangle())
    .onHover { scene.hoverEdge($0) }
    .animation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.18), value: scene.sidebarVisible)
  }
}

private struct TopBar: View {
  let scene: BrowserScene

  var body: some View {
    VStack(spacing: 4) {
      HStack(spacing: 6) {
        if scene.tiled { WindowGrip() }
        HistoryControls(scene: scene)
        AddressField(scene: scene).layoutPriority(1)
        if scene.mode == .minimal {
          Menu {
            ForEach(scene.window.tabs, id: \.id) { tab in
              Button(tab.label) { scene.perform(.select, tab.id.uuidString) }
            }
          } label: {
            Label(String(scene.window.tabs.count), systemImage: "square.on.square")
          }
          .menuStyle(.borderlessButton).fixedSize().help("Tabs")
        }
        IconButton(title: "Neuer Tab", icon: "plus") { scene.perform(.showLocation, "new") }
        ProfileMenu(scene: scene).frame(maxWidth: 122)
        ModeMenu(scene: scene)
      }
      .padding(.horizontal, 10)
      if scene.mode == .horizontal {
        TabStrip(scene: scene, horizontal: true).frame(height: 36)
      }
    }
    .padding(.vertical, 6)
    .background(.regularMaterial)
  }
}
