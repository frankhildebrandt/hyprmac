import AppKit
import HyprAvatarControl
import HyprIPC
import UniformTypeIdentifiers

/// Lets the user choose the file or folder that a command needs as its last value.
enum FilePanel: Equatable {
  case medium, recording, talk, addon, film, slides

  /// The value for the command, or nil if the user cancels.
  @MainActor func choose() -> String? {
    let panel = panel
    guard panel.runModal() == .OK, let url = panel.url else { return nil }
    return try? value(url)
  }

  /// The panel for new files has already asked before it returns an existing one.
  func value(_ url: URL) throws -> String {
    switch self {
    case .addon: url.path
    case .medium, .recording, .talk: try Wire.encode(["file": url.path])
    case .film, .slides: try Wire.encode(["file": url.path, "replace": true])
    }
  }

  @MainActor private var panel: NSSavePanel {
    switch self {
    case .medium: Self.open([.image, .movie])
    case .recording: Self.open([.movie])
    case .talk: Self.open([.pdf] + TalkFile.types.compactMap { UTType(filenameExtension: $0) })
    case .addon: Self.openFolder()
    case .film: Self.save(.mpeg4Movie)
    case .slides: Self.save(.pdf)
    }
  }

  @MainActor private static func open(_ types: [UTType]) -> NSOpenPanel {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = types
    return panel
  }

  @MainActor private static func openFolder() -> NSOpenPanel {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    return panel
  }

  @MainActor private static func save(_ type: UTType) -> NSSavePanel {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [type]
    return panel
  }
}
