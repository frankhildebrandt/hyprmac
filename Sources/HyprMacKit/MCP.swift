extension RPC {
  /// The main prompt. It names what a model would not expect behind the names of the tools.
  private static let instructions = """
    Control the windows, browser, terminal, dictation and stage of this Mac. Read the status of an \
    app before you change it.
    HyprAvatar is a stage with a presenter. Use avatar_display_set to show lists, KPIs, \
    charts, flowcharts, project plans, tables or images beside the figure. Check its \
    description for the available formats. The figure can point \
    at details. Before presenting, read avatar_prop_list once for installed objects and their \
    functions. For a writable board, a gauge or a spinning wheel, check what each prop can do. \
    Place one with avatar_prop_set and operate it with avatar_prop_call. Figures and rooms \
    can have functions too. Discover them with avatar_addon_list and use avatar_addon_call. \
    Use avatar_say for speech, avatar_effect for a highlight and avatar_deck_open for a talk \
    with several slides. Use avatar_notice_set for messages or background progress without \
    replacing the slide.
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
