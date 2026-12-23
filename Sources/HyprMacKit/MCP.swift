extension RPC {
  /// The main prompt. It names what a model would not expect behind the names of the tools.
  private static let instructions = """
    Control the windows, browser, terminal, dictation and stage of this Mac. Read the status of an \
    app before you change it.
    HyprAvatar is a stage with a presenter. Props can stand next to the figure and have functions \
    of their own, such as a wheel that spins. When you present or explain something on the stage, \
    read avatar_prop_list once: it says what each prop is for. Place a prop \
    with avatar_prop_set, then use its functions with avatar_prop_call. Figures and rooms can have \
    functions too: avatar_addon_list describes them, avatar_addon_call uses them. Show text, \
    lists, numbers, charts, diagrams of a process or an architecture, and pictures with \
    avatar_display_set; the figure points at them. \
    avatar_say lets it speak. avatar_deck_open starts a talk of several slides, also in the \
    design of a company. avatar_film_export makes a film or a PDF of it. avatar_notice_set \
    shows a message or progress. avatar_effect marks a highlight.
    """

  static func discovery(_ method: String, params: Object) -> Object? {
    switch method {
    case "initialize":
      let versions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
      let version = params["protocolVersion"] as? String ?? ""
      return [
        "protocolVersion": versions.contains(version) ? version : versions[0],
        "capabilities": ["tools": Object()], "serverInfo": ["name": "HyprMac", "version": "0.1.0"],
        "instructions": instructions,
      ]
    case "ping": return [:]
    case "tools/list": return ["tools": Command.all.map(\.schema)]
    default: return nil
    }
  }
}
