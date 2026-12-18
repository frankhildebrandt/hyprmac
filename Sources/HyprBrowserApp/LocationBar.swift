import HyprBrowserControl
import HyprBrowserKit
import SwiftUI

struct LocationBar: View {
  let scene: BrowserScene
  let entry: LocationEntry

  private var connection: T3Connection? { scene.connections?.profiles[scene.window.workspace] }

  var body: some View {
    GeometryReader { proxy in
      let margin = min(72, proxy.size.height * 0.1)
      ZStack(alignment: .top) {
        Color.black.opacity(0.19).onTapGesture { scene.showLocation(nil) }
        VStack(spacing: 0) {
          HStack(spacing: 12) {
            Image(systemName: entry.target == .new ? "plus.square" : "globe")
              .foregroundStyle(.secondary)
            LocationField(scene: scene, entry: entry, text: scene.text).id(entry.id)
            Text(entry.target == .new ? scene.text("New Tab") : scene.text("Current Tab"))
              .font(.caption).foregroundStyle(.secondary).fixedSize()
            IconButton(title: scene.text("Cancel"), icon: "xmark.circle.fill") {
              scene.showLocation(nil)
            }
          }
          .font(.title3)
          .frame(height: 52)
          .padding(.horizontal, 16)
          Divider()
          if SearchEngine.threadQuery(entry.input) != nil {
            if connection?.capabilities == nil {
              if scene.selected?.content == .protectedT3 {
                Text(scene.text("Protected T3 Pin")).padding()
              } else {
                if let failure = connection?.failure {
                  Text(failure.notice(scene.text)).foregroundStyle(.secondary)
                }
                T3Login(scene: scene, connection: connection) {
                  scene.connectForSearch($0, from: entry.id)
                }
                .id(entry.id)
                .frame(maxHeight: 250)
              }
            }
          } else if entry.webThread != nil {
            VStack {
              Button(scene.text("Open on app.t3.codes")) { scene.submitLocation() }
                .buttonStyle(.borderedProminent)
              if (try? ThreadLink.parse(entry.text)) != nil {
                HStack {
                  Button(scene.text("Open T3 Tab")) { scene.submitLocation(dedicated: false) }
                  Button(scene.text("Open Separate T3 Window")) {
                    scene.submitLocation(dedicated: true)
                  }
                }
              }
            }
            .padding()
          } else {
            suggestions(height: max(0, proxy.size.height - margin - 88))
          }
        }
        .frame(maxWidth: 620)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(.primary.opacity(0.12)) }
        .shadow(color: .black.opacity(0.23), radius: 24, y: 10)
        .padding(.horizontal, 24)
        .padding(.top, margin)
      }
    }
  }

  private func suggestions(height: CGFloat) -> some View {
    let matches = scene.locationMatches
    let input = entry.input.trimmingCharacters(in: .whitespacesAndNewlines)
    let target = try? scene.settings.searchEngine.resolve(input)
    let direct = (try? BrowserAddress.resolve(input)) != nil
    let provider = target.flatMap { URL(string: $0)?.host }
    let title =
      direct
      ? scene.text("Open Address")
      : provider.map { scene.text("Search with %@", $0) } ?? scene.text("Search the Web")
    return ScrollViewReader { reader in
      ScrollView {
        VStack(spacing: 2) {
          row(
            icon: direct ? "arrow.up.right" : "magnifyingglass",
            title: target == nil
              ? (input.isEmpty ? scene.text("Address or Search") : scene.text("Invalid Address"))
              : title,
            subtitle: input.isEmpty
              ? scene.text("Use the arrow keys to select an open tab") : input,
            tab: nil
          )
          .disabled(target == nil)
          .id(entry.id)
          ForEach(matches, id: \.id) { tab in
            row(
              icon: tab.pin == nil ? "square.on.square" : tab.symbol, title: scene.tabTitle(tab),
              subtitle: tab.address, tab: tab.id)
          }
        }
        .padding(7)
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: min(height, 14 + CGFloat(1 + matches.count) * 50))
      .onChange(of: entry.selection) { _, selection in reader.scrollTo(selection ?? entry.id) }
    }
  }

  private func row(icon: String, title: String, subtitle: String, tab: UUID?) -> some View {
    let selected = entry.selection == tab
    return Button {
      scene.location?.selection = tab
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
        if tab != nil {
          Text(scene.text("Switch to Tab")).font(.caption).foregroundStyle(.secondary)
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
