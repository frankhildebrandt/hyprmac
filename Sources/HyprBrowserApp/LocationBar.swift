import HyprBrowserControl
import HyprBrowserKit
import SwiftUI

struct LocationBar: View {
  let scene: BrowserScene
  let entry: LocationEntry

  private var connection: T3Connection? { scene.activeConnection }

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
          if entry.threadsOnly && connection?.capabilities == nil {
            if scene.selected?.content == .protectedT3 {
              Text(scene.text("Protected T3 Pin")).padding()
            } else if connection?.busy == true {
              ProgressView(scene.text("Loading")).padding()
            } else {
              if let failure = connection?.failure, connection?.canResume != true {
                Text(failure.notice(scene.text)).foregroundStyle(.secondary)
              }
              T3Login(scene: scene, connection: connection) {
                scene.connectForSearch($0, from: entry.id)
              }
              .id(entry.id)
              .frame(maxHeight: min(250, max(0, proxy.size.height - margin - 88)))
            }
          } else if entry.webThread != nil || entry.canOpenNatively {
            VStack {
              if entry.webThread != nil {
                Button(scene.text("Open on app.t3.codes")) { scene.submitLocation() }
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
              height: max(0, proxy.size.height - margin - 88))
          }
        }
        .onChange(of: connection?.capabilities) { _, _ in scene.refreshThreads() }
        .frame(maxWidth: 620)
        .background(.regularMaterial, in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).stroke(.primary.opacity(0.12)) }
        .shadow(color: .black.opacity(0.23), radius: 24, y: 10)
        .padding(.horizontal, 24)
        .padding(.top, margin)
      }
    }
  }
}
