import HyprT3
import SwiftUI

struct T3Projects: View {
  let scene: BrowserScene
  let connection: T3Connection
  private var catalog: T3Catalog { connection.catalog }
  @State private var visible = false

  var body: some View {
    Button("Projekte", systemImage: "folder") {
      visible = true
      if catalog.projects.isEmpty { scene.perform(.projectsT3, "first") }
    }
    .popover(isPresented: $visible) {
      ScrollView {
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Text("Projekte").font(.headline)
            Spacer()
            Button(scene.text("Reload")) { scene.perform(.projectsT3, "first") }
          }
          ForEach(catalog.projects) { project in
            Button {
              scene.perform(.threadsT3, project.key, "first")
            } label: {
              Label(
                project.item.title,
                systemImage: project.key == catalog.project ? "folder.fill" : "folder")
            }
            .buttonStyle(.plain)
          }
          if catalog.projectCursor != nil {
            Button("Weitere Projekte") { scene.perform(.projectsT3, "next") }
          }
          if let key = catalog.project {
            Divider()
            Text("Threads").font(.headline)
            ForEach(catalog.threads) { thread in
              HStack {
                if thread.item.readOnly {
                  Image(systemName: "lock").accessibilityLabel("Nur lesen")
                }
                Text(verbatim: thread.item.title).lineLimit(2)
                Spacer()
                openMenu(thread.key)
              }
            }
            if catalog.threadCursor != nil {
              Button("Weitere Threads") { scene.perform(.threadsT3, key, "next") }
            }
            if connection.capabilities?.canLaunch == true && connection.outstanding == nil {
              NewThread(scene: scene, key: key).id(key)
            }
          }
          if let launched = catalog.launched {
            HStack {
              Text("Thread gestartet")
              Spacer()
              openMenu(launched.key)
            }
          }
          if connection.busy { ProgressView().controlSize(.small) }
        }
        .padding()
        .disabled(connection.busy)
      }
      .frame(width: 350, height: 360)
    }
  }

  private func openMenu(_ key: String) -> some View {
    Menu("Öffnen") {
      Button("Als Tab") { choose(key, "tab") }
      Button("In eigenem Fenster") { choose(key, "window") }
    }.fixedSize()
  }

  private func choose(_ key: String, _ placement: String) {
    visible = false
    scene.perform(.chooseT3, placement, key)
  }
}

private struct NewThread: View {
  let scene: BrowserScene
  let key: String
  @State private var message = ""

  var body: some View {
    Divider()
    TextField("Erste Nachricht", text: $message, axis: .vertical)
    Button("Neuen Thread starten") {
      scene.perform(.launchT3, key, message)
      message = ""
    }
    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
  }
}
