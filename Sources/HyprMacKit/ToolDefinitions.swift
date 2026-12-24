import Foundation
import HyprAvatarControl
import HyprBrowserControl
import HyprIPC

extension ToolApp {
  var actions: [Action] {
    switch self {
    case .desktop: Command.desktop
    case .browser: BrowserCommand.actions
    case .terminal: TerminalCommand.publicActions
    case .voice: VoiceCommand.actions
    case .avatar: AvatarCommand.actions
    }
  }

  package func catalog() throws -> Data {
    try Data(Wire.encode(catalog(actions)).utf8)
  }
}
