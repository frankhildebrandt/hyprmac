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
