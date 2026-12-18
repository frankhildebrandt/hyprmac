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
          Text("Keine Treffer").font(.callout).foregroundStyle(.secondary)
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
            Text(tab.label).font(.system(size: 12, weight: selected ? .medium : .regular))
            if let owner = scene.origin(of: tab) {
              Text("Profil \(owner)").font(.system(size: 10)).foregroundStyle(.secondary)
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
        IconButton(title: tab.pin == nil ? "Tab schließen" : "Pin entladen", icon: "xmark") {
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
    .help(scene.tabTitle(tab) + "\n" + tab.address)
  }
}

extension BrowserTab {
  var symbol: String {
    if !isWeb && pin == nil { return "bubble.left.and.text.bubble.right" }
    guard let pin else { return address == "about:blank" ? "square.dashed" : "globe" }
    let symbol = pin.scope == .window ? "pin.circle" : "pin"
    return pin.isUnloaded ? symbol : symbol + ".fill"
  }

  var label: String {
    let icon = pin?.icon.map { $0 + " " } ?? ""
    return icon + (pin?.name ?? pageLabel)
  }

  private var pageLabel: String {
    if case .t3(let target) = content { return "T3 · " + target.threadID }
    if !title.isEmpty { return title }
    if address == "about:blank" { return "Neuer Tab" }
    return URL(string: address)?.host ?? address
  }
}
