import HyprAvatarControl

/// Something that the user can do. It sends the same command as the command line.
struct StageAction: Equatable, Identifiable {
  let title: String
  /// Without the last value if a panel asks for it.
  let args: [String]
  let panel: FilePanel?
  /// Whether the stage already shows it.
  let isOn: Bool
  let isEnabled: Bool

  var id: [String] { args }

  init(
    _ title: String, _ command: AvatarCommand, _ values: String..., panel: FilePanel? = nil,
    isOn: Bool = false, isEnabled: Bool = true
  ) {
    (self.title, args) = (title, [command.rawValue] + values)
    (self.panel, self.isOn, self.isEnabled) = (panel, isOn, isEnabled)
  }

  /// A call of a function that an add-on brings along.
  init(_ title: String, calling args: [String], isOn: Bool = false) {
    (self.title, self.args) = (title, args)
    (panel, self.isOn, isEnabled) = (nil, isOn, true)
  }

  /// The complete command, or nil if the user cancels the panel.
  @MainActor func command() -> [String]? {
    guard let panel else { return args }
    return panel.choose().map { args + [$0] }
  }
}
