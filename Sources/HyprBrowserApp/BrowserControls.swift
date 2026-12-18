import HyprBrowserKit
import SwiftUI

struct WindowGrip: View {
  var body: some View {
    Image(systemName: "circle.grid.2x2.fill")
      .font(.caption)
      .foregroundStyle(.secondary)
      .frame(width: 24, height: 26)
      .contentShape(Rectangle())
      .gesture(WindowDragGesture())
      .accessibilityLabel("Fenster verschieben")
      .help("Fenster verschieben")
  }
}

struct IconButton: View {
  let title: LocalizedStringKey
  let icon: String
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      Image(systemName: icon)
        .font(.system(size: 13, weight: .medium))
        .frame(width: 26, height: 26)
        .background(.primary.opacity(hovering ? 0.09 : 0), in: .rect(cornerRadius: 7))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hovering = $0 }
    .help(title)
    .accessibilityLabel(title)
  }
}

struct HistoryControls: View {
  let scene: BrowserScene

  var body: some View {
    HStack(spacing: 1) {
      IconButton(title: "Zurück", icon: "chevron.left") { scene.perform(.back) }
        .disabled(scene.page?.canGoBack != true)
      IconButton(title: "Vor", icon: "chevron.right") { scene.perform(.forward) }
        .disabled(scene.page?.canGoForward != true)
      if scene.page?.loading == true {
        IconButton(title: "Laden stoppen", icon: "xmark") { scene.perform(.stop) }
      } else {
        IconButton(title: "Neu laden", icon: "arrow.clockwise") { scene.perform(.reload) }
          .disabled(scene.page == nil)
      }
    }
  }
}

struct ModeMenu: View {
  let scene: BrowserScene

  var body: some View {
    Menu {
      ForEach(BrowserMode.allCases, id: \.self) { mode in
        Button {
          scene.perform(.viewMode, mode.rawValue)
        } label: {
          Label(mode.label, systemImage: mode.symbol)
        }
      }
      Divider()
      Button("Lua-Vorgabe übernehmen") { scene.perform(.viewMode, "configured") }
      Divider()
      Button("Fenster benennen …") { scene.beginNaming(.window) }
    } label: {
      Image(systemName: scene.mode.symbol).frame(width: 24, height: 26)
    }
    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    .help("Fensteransicht").accessibilityLabel("Fensteransicht")
  }
}

extension BrowserMode {
  var label: String {
    switch self {
    case .vertical: "Vertikale Tabs"
    case .horizontal: "Horizontale Tabs"
    case .minimal: "Kompakte Leiste"
    case .content: "Nur Inhalt"
    }
  }

  var symbol: String {
    switch self {
    case .vertical: "sidebar.left"
    case .horizontal: "rectangle.topthird.inset.filled"
    case .minimal: "rectangle.compress.vertical"
    case .content: "rectangle"
    }
  }
}
