import HyprBrowserKit
import SwiftUI

struct TabStrip: View {
  let scene: BrowserScene
  let horizontal: Bool

  var body: some View {
    ScrollViewReader { reader in
      ScrollView(horizontal ? .horizontal : .vertical) {
        if horizontal {
          LazyHStack(spacing: 4) { tabs }.padding(.horizontal, 8)
        } else {
          LazyVStack(spacing: 3) { tabs }.padding(.horizontal, 8)
        }
      }
      .scrollIndicators(.automatic)
      .onAppear { revealSelection(reader) }
      .onChange(of: scene.window.selection) { _, _ in revealSelection(reader) }
      .onChange(of: scene.selected?.pin?.scope) { _, _ in revealSelection(reader) }
      .onChange(of: scene.window.workspace) { _, _ in revealSelection(reader) }
      .overlay {
        if scene.matches.isEmpty && !scene.search.isEmpty {
          Text(scene.text("No Results")).font(.callout).foregroundStyle(.secondary)
        }
      }
    }
  }

  private var tabs: some View {
    ForEach(scene.matches, id: \.id) { tab in
      TabItem(scene: scene, tab: tab)
        .frame(width: horizontal ? 184 : nil)
        .id(tab.id)
    }
  }

  private func revealSelection(_ reader: ScrollViewProxy) {
    if let id = scene.window.selection { reader.scrollTo(id) }
  }
}

private struct TabItem: View {
  let scene: BrowserScene
  let tab: BrowserTab
  @State private var hovering = false
  private var selected: Bool { scene.window.selection == tab.id }

  var body: some View {
    HStack(spacing: 2) {
      Button {
        scene.perform(.select, tab.id.uuidString)
      } label: {
        HStack(spacing: 8) {
          Image(systemName: tab.symbol)
            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
          VStack(alignment: .leading, spacing: 0) {
            Text(tab.label(scene.text)).font(
              .system(size: 12, weight: selected ? .medium : .regular))
            if let owner = scene.origin(of: tab) {
              Text(scene.text("Profile %@", owner)).font(.system(size: 10)).foregroundStyle(
                .secondary)
            }
          }
          .lineLimit(1).truncationMode(.tail)
          Spacer(minLength: 0)
        }
        .padding(.leading, 9)
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(scene.tabTitle(tab))
      .accessibilityAddTraits(selected ? .isSelected : [])
      if (selected || hovering) && tab.pin?.isUnloaded != true {
        IconButton(title: tab.closeLabel(scene.text), icon: "xmark") {
          scene.perform(.closeTab, tab.id.uuidString)
        }
        .padding(.trailing, 3)
      }
    }
    .background(
      selected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(hovering ? 0.06 : 0),
      in: .rect(cornerRadius: 8)
    )
    .onHover { hovering = $0 }
    .contextMenu { TabMenuItems(scene: scene, tab: tab) }
    .help("\(scene.tabTitle(tab))\n\(tab.address)")
  }
}
