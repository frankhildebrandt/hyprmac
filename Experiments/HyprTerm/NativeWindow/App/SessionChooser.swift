import HyprWindowing
import SwiftUI
import TerminalWindow

/// The same palette appears inside a terminal or on its own when every session is hidden.
struct SessionChooser: View {
  let picker: SessionPicker
  let settings: WindowSettings
  let standalone: Bool
  let finish: (UUID?) -> Void

  var body: some View {
    GeometryReader { proxy in
      let margin = standalone ? 0 : min(72, proxy.size.height * 0.1)
      ZStack(alignment: .top) {
        if !standalone { Color.black.opacity(0.19).onTapGesture { finish(nil) } }
        VStack(spacing: 0) {
          header
          Divider()
          results(height: max(0, proxy.size.height - margin - (standalone ? 54 : 74)))
        }
        .quickPickerSurface()
        .padding(.horizontal, standalone ? 0 : 24)
        .padding(.top, margin)
      }
    }
  }

  private var header: some View {
    HStack(spacing: 12) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      PickerField(
        input: picker.query, placeholder: settings.text("Search sessions"),
        label: settings.text("Search sessions"), change: { picker.query = $0 },
        perform: { command in
          switch command {
          case .move(let step): picker.move(by: step)
          case .cancel: finish(nil)
          case .submit: if let id = picker.selection { finish(id) }
          }
          return true
        })
      Text(settings.text("Sessions")).font(.caption).foregroundStyle(.secondary).fixedSize()
      Button {
        finish(nil)
      } label: {
        Image(systemName: "xmark.circle.fill")
      }
      .buttonStyle(.plain).foregroundStyle(.secondary)
      .accessibilityLabel(settings.text("Cancel"))
    }
    .font(.title3).frame(height: 52).padding(.horizontal, 16)
  }

  private func results(height: CGFloat) -> some View {
    let rows = picker.matches
    let selected = picker.selection
    return ScrollViewReader { reader in
      ScrollView {
        VStack(spacing: 2) {
          if rows.isEmpty {
            Text(settings.text("No Results")).foregroundStyle(.secondary).frame(height: 48)
          }
          ForEach(rows) { row in
            Button {
              finish(row.id)
            } label: {
              PickerLabel(
                icon: row.state == .background ? "moon" : "terminal",
                title: row.title, subtitle: row.directory, action: stateName(row.state),
                selected: selected == row.id)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected == row.id ? .isSelected : [])
          }
        }
        .padding(7)
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: min(height, 14 + CGFloat(max(1, rows.count)) * 50))
      .onChange(of: selected) { _, id in if let id { reader.scrollTo(id) } }
    }
  }

  private func stateName(_ state: TerminalSessionInfo.State) -> String {
    switch state {
    case .current: settings.text("Current")
    case .open: settings.text("Open")
    case .background: settings.text("In Background")
    }
  }
}
