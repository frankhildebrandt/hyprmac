extension RPC {
  /// The main prompt. It names what a model would not expect behind the names of the tools.
  private static let instructions = """
    Control the windows, browser, terminal, dictation and stage of this Mac. Read the status of an \
    app before you change it.
    HyprAvatar's presenter can point at lists, KPIs, charts, flowcharts, project plans, \
    tables or images. See avatar_display_set for available formats. Before presenting, \
    read avatar_prop_list once to check what props like a writable board, gauge or spinning \
    wheel can do. Place props with avatar_prop_set and operate them with avatar_prop_call. \
    Find figures, rooms and designs with avatar_addon_list. Use avatar_addon_call for figure \
    and room functions. avatar_use sets a card design. Pass hologram for the default. \
    avatar_status shows the scene and design. avatar_scene_reset restores both from Lua. \
    Use avatar_say for speech and avatar_effect for highlights. avatar_deck_open starts a \
    talk with an optional company design. avatar_film_export saves the talk as an MP4 or its \
    slides as a PDF. avatar_notice_set shows messages or background progress without replacing \
    the slide.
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
