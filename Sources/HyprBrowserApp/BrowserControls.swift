import HyprBrowserKit
import HyprConfig
import SwiftUI

struct WindowGrip: View {
  let scene: BrowserScene
  var body: some View {
    Image(systemName: "circle.grid.2x2.fill")
      .font(.caption)
      .foregroundStyle(.secondary)
      .frame(width: 24, height: 26)
      .contentShape(Rectangle())
      .gesture(WindowDragGesture())
      .accessibilityLabel(scene.text("Move Window"))
      .help(scene.text("Move Window"))
  }
}

struct IconButton: View {
  let title: String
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
      IconButton(title: scene.text("Back"), icon: "chevron.left") { scene.perform(.back) }
        .disabled(scene.page?.canGoBack != true)
      IconButton(title: scene.text("Forward"), icon: "chevron.right") { scene.perform(.forward) }
        .disabled(scene.page?.canGoForward != true)
      if scene.page?.loading == true {
        IconButton(title: scene.text("Stop Loading"), icon: "xmark") { scene.perform(.stop) }
      } else {
        IconButton(title: scene.text("Reload"), icon: "arrow.clockwise") { scene.perform(.reload) }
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
          Label(mode.label(scene.text), systemImage: mode.symbol)
        }
      }
      Divider()
      Button(scene.text("Use Lua Settings")) { scene.perform(.viewMode, "configured") }
      Divider()
      Button(scene.text("Name Window…")) { scene.beginNaming(.window) }
    } label: {
      Image(systemName: scene.mode.symbol).frame(width: 24, height: 26)
    }
    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
    .help(scene.text("Window View")).accessibilityLabel(scene.text("Window View"))
  }
}

extension BrowserMode {
  func label(_ text: AppText) -> String {
    switch self {
    case .vertical: text("Vertical Tabs")
    case .horizontal: text("Horizontal Tabs")
    case .minimal: text("Compact Bar")
    case .content: text("Content Only")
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
