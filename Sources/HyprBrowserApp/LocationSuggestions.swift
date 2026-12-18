import HyprBrowserControl
import HyprBrowserKit
import SwiftUI

struct LocationSuggestions: View {
  let scene: BrowserScene
  let entry: LocationEntry
  let selection: UUID?
  let height: CGFloat

  var body: some View {
    let tabs = scene.locationMatches
    let threads = scene.threadMatches
    let partial = entry.threadsOnly && scene.activeConnection?.search.partial == true
    let count = tabs.count + threads.count + (entry.threadsOnly ? 0 : 1) + (partial ? 1 : 0)
    ScrollViewReader { reader in
      ScrollView {
        VStack(spacing: 2) {
          if !entry.threadsOnly { address }
          if partial {
            Label(
              scene.text("Some threads may be missing from the results."),
              systemImage: "info.circle"
            )
            .font(.callout).foregroundStyle(.secondary).frame(height: 48)
          }
          ForEach(tabs, id: \.id) { tab in
            row(
              icon: tab.pin == nil ? "square.on.square" : tab.symbol, title: scene.tabTitle(tab),
              subtitle: tab.address, id: tab.id, action: scene.text("Switch to Tab"))
          }
          ForEach(threads) { match in
            row(
              icon: "bubble.left.and.text.bubble.right", title: match.title,
              subtitle: scene.text("T3 Code · Project %@", match.project),
              id: match.id, action: scene.text("Open on app.t3.codes"))
          }
          if count == 0 { empty.frame(height: 48) }
        }
        .padding(7)
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: min(height, 14 + CGFloat(max(1, count)) * 50))
      .onChange(of: selection) { _, id in reader.scrollTo(id ?? entry.id) }
    }
  }

  @ViewBuilder private var empty: some View {
    let search = scene.activeConnection?.search
    if search?.loading == true {
      ProgressView(scene.text("Loading")).controlSize(.small)
    } else if let failure = search?.failure {
      Text(failure.notice(scene.text))
    } else {
      Text(scene.text("No Results")).foregroundStyle(.secondary)
    }
  }

  private var address: some View {
    let input = entry.text
    let target = try? scene.settings.searchEngine.resolve(input)
    let direct = (try? BrowserAddress.resolve(input)) != nil
    let provider = target.flatMap { URL(string: $0)?.host }
    let title =
      direct
      ? scene.text("Open Address")
      : provider.map { scene.text("Search with %@", $0) } ?? scene.text("Search the Web")
    return row(
      icon: direct ? "arrow.up.right" : "magnifyingglass",
      title: target == nil
        ? (input.isEmpty ? scene.text("Address or Search") : scene.text("Invalid Address"))
        : title,
      subtitle: input.isEmpty
        ? scene.text("Type @t3 to search T3 threads") : input,
      id: nil
    )
    .disabled(target == nil)
    .id(entry.id)
  }

  private func row(icon: String, title: String, subtitle: String, id: UUID?, action: String? = nil)
    -> some View
  {
    let selected = selection == id
    return Button {
      guard scene.location?.id == entry.id, scene.location?.input == entry.input else { return }
      scene.location?.selection = id
      scene.submitLocation()
    } label: {
      HStack(spacing: 12) {
        Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 20)
        VStack(alignment: .leading, spacing: 2) {
          Text(title).fontWeight(.medium)
          Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        Spacer(minLength: 4)
        if let action {
          Text(action).font(.caption).foregroundStyle(.secondary)
        }
        if selected { Image(systemName: "return").foregroundStyle(.secondary) }
      }
      .padding(.horizontal, 12)
      .frame(height: 48)
      .background(Color.accentColor.opacity(selected ? 0.16 : 0), in: .rect(cornerRadius: 11))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
