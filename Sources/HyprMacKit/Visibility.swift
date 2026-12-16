struct Visibility {
  enum Action { case minimize, restore, leave }
  let visible: Bool
  let minimized: Bool
  let owned: Bool
  var action: Action {
    if visible && minimized && owned { return .restore }
    if !visible && !minimized { return .minimize }
    return .leave
  }
}

extension Desktop {
  func visibility(of workspace: String, minimized: Bool, owned: Bool) -> Visibility.Action {
    guard isAvailable(workspace) else { return .leave }
    let shown = areas.keys.contains { visible[$0] == workspace }
    return Visibility(visible: shown, minimized: minimized, owned: owned).action
  }
}
