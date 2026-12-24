import AppKit
import HyprConfig
import HyprWindowing
import SwiftUI

struct LauncherView: View {
  let search: LauncherSearch
  let text: AppText
  let finish: (LauncherEntry?) -> Void

  var body: some View {
    GeometryReader { proxy in
      VStack(spacing: 0) {
        header
        Divider()
        results(height: max(0, proxy.size.height - 88))
      }
      .quickPickerSurface()
      .padding(.horizontal, 24)
      .padding(.top, 8)
    }
  }

  private var header: some View {
    HStack(spacing: 12) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      PickerField(
        input: search.query, placeholder: text("Search windows, actions and apps"),
        label: text("Search windows, actions and apps"), change: { search.query = $0 },
        perform: { command in
          switch command {
          case .move(let step): search.move(by: step)
          case .cancel: finish(nil)
          case .submit: if let entry = search.selected { finish(entry) }
          }
          return true
        })
      Button {
        finish(nil)
      } label: {
        Image(systemName: "xmark.circle.fill")
      }
      .buttonStyle(.plain).foregroundStyle(.secondary)
      .accessibilityLabel(text("Cancel"))
    }
    .font(.title3).frame(height: 52).padding(.horizontal, 16)
  }

  private func results(height: CGFloat) -> some View {
    let rows = search.matches
    let selection = search.selection
    return ScrollViewReader { reader in
      ScrollView {
        LazyVStack(spacing: 2) {
          if rows.isEmpty {
            Text(text("No Results")).foregroundStyle(.secondary).frame(height: 48)
          }
          ForEach(rows) { entry in row(entry, selected: entry.id == selection) }
        }
        .padding(7)
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: min(height, 14 + CGFloat(max(1, rows.count)) * 50))
      .onChange(of: selection) { _, id in if let id { reader.scrollTo(id) } }
    }
  }

  private func row(_ entry: LauncherEntry, selected: Bool) -> some View {
    Button {
      finish(entry)
    } label: {
      PickerLabel(
        icon: entry.kind.symbol, image: entry.bundle.flatMap(AppIcons.icon), title: entry.title,
        subtitle: entry.subtitle.isEmpty ? text(entry.kind.label) : entry.subtitle,
        action: entry.detail, selected: selected)
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

extension LauncherEntry.Kind {
  fileprivate var symbol: String {
    switch self {
    case .window: "macwindow"
    case .action: "bolt"
    case .tab: "square.on.square"
    case .shortcut: "keyboard"
    case .workspace: "rectangle.3.group"
    case .command: "gearshape"
    case .app: "app"
    case .web: "globe"
    }
  }

  fileprivate var label: String {
    switch self {
    case .window: "Window"
    case .action: "Lua Action"
    case .tab: "Browser Tab"
    case .shortcut: "Lua Shortcut"
    case .workspace, .command: "HyprMac"
    case .app: "App"
    case .web: "Search the Web"
    }
  }
}

@MainActor private enum AppIcons {
  private static var cache: [String: NSImage] = [:]

  static func icon(_ bundle: String) -> NSImage? {
    if let icon = cache[bundle] { return icon }
    let icon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
      .map { NSWorkspace.shared.icon(forFile: $0.path) }
    cache[bundle] = icon
    return icon
  }
}
