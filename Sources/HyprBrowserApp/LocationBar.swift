import HyprBrowserControl
import HyprBrowserKit
import HyprWindowing
import SwiftUI

struct LocationBar: View {
  let scene: BrowserScene
  let entry: LocationEntry
  /// The input row and the space that stays free below the picker.
  private static let reservedHeight = 88.0

  private var connection: T3Connection? { scene.activeConnection }

  var body: some View {
    GeometryReader { proxy in
      let margin = min(72, proxy.size.height * 0.1)
      let available = max(0, proxy.size.height - margin - Self.reservedHeight)
      ZStack(alignment: .top) {
        Color.black.opacity(0.19).onTapGesture { scene.showLocation(nil) }
        VStack(spacing: 0) {
          HStack(spacing: 12) {
            Image(systemName: entry.target == .new ? "plus.square" : "globe")
              .foregroundStyle(.secondary)
            LocationField(scene: scene, entry: entry).id(entry.id)
            Text(entry.target == .new ? scene.text("New Tab") : scene.text("Current Tab"))
              .font(.caption).foregroundStyle(.secondary).fixedSize()
            if entry.threadsOnly, let connection, scene.selected?.content != .protectedT3 {
              Button(scene.text("Disconnect")) {
                scene.disconnectForSearch(connection, from: entry.id)
              }
              .font(.caption).controlSize(.small)
              .help(scene.text("Disconnect T3 in This Profile"))
            }
            IconButton(title: scene.text("Cancel"), icon: "xmark.circle.fill") {
              scene.showLocation(nil)
            }
          }
          .font(.title3)
          .frame(height: 52)
          .padding(.horizontal, 16)
          Divider()
          if entry.threadsOnly && scene.searchConnection?.capabilities == nil {
            LocalSearchLogin(scene: scene, entry: entry)
              .frame(maxHeight: min(250, available))
          } else if entry.webThread != nil || entry.canOpenNatively {
            VStack {
              if entry.webThread != nil {
                Button(scene.text("Open in Local T3")) { scene.submitLocation() }
                  .buttonStyle(.borderedProminent)
              }
              if entry.canOpenNatively {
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
            LocationSuggestions(
              scene: scene, entry: entry, selection: scene.selectedLocationID,
              height: available)
          }
        }
        .onChange(of: connection?.capabilities) { _, _ in scene.refreshThreads() }
        .quickPickerSurface()
        .padding(.horizontal, 24)
        .padding(.top, margin)
      }
    }
  }
}
