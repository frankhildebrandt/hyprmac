enum VisibilityAction { case minimize, restore, leave }

extension Desktop {
  /// Restore only what HyprMac minimized itself.
  func visibility(of workspace: String, minimized: Bool, owned: Bool) -> VisibilityAction {
    guard isAvailable(workspace) else { return .leave }
    let shown = areas.keys.contains { visible[$0] == workspace }
    if shown && minimized && owned { return .restore }
    return shown || minimized ? .leave : .minimize
  }
}
