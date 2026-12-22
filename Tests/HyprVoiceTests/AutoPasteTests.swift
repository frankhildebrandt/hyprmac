import AppKit
import HyprDictation
import HyprVoice
import Testing

@Test @MainActor func theElectronTextFieldIsExposedBeforeItsIdentityIsCaptured() {
  let app = AXUIElementCreateApplication(91000)
  let field = AXUIElementCreateApplication(91001)
  var active = false
  let result = Target.read(
    pid: 91000, application: app, secure: false, electron: true, enable: { active = true },
    element: { _, key in
      if key == kAXFocusedWindowAttribute { return app }
      return active ? field : nil
    })
  #expect(
    result.matches(Focus(pid: 91000, window: app, field: field, selection: nil, secure: false)))
}

@Test @MainActor func theFieldCanSupplyItsWindowWhenTheAppOmitsTheFocusedWindow() {
  let app = AXUIElementCreateApplication(91000)
  let field = AXUIElementCreateApplication(91001)
  let window = AXUIElementCreateApplication(91002)
  let target = Target.read(pid: 91000, application: app, secure: false) { element, key in
    if CFEqual(element, app), key == kAXFocusedUIElementAttribute { return field }
    if CFEqual(element, field), key == kAXWindowAttribute { return window }
    return nil
  }
  #expect(
    target.matches(Focus(pid: 91000, window: window, field: field, selection: nil, secure: false)))
}

@Test @MainActor func onlyDefinitiveAXRejectionsAllowOnePasteInTheSameField() async {
  for error: AXError in [
    .success, .attributeUnsupported, .notImplemented, .cannotComplete, .invalidUIElement, .failure,
  ] {
    var pastes = 0
    let result = await Insertion.direct.deliver {
      error
    } paste: {
      pastes += 1
      return true
    }
    let rejected = error == .attributeUnsupported || error == .notImplemented
    #expect(pastes == (rejected ? 1 : 0))
    #expect(result == (error == .success || rejected))
  }
}

@Test func anInsertionPointIdentifiesCustomEditorsWithoutAnEditableAttribute() {
  for role in ["AXGroup", "AXWebArea", "AXUnknown"] {
    #expect(
      Insertion.method(
        role: role, editable: nil, writableSelection: false, insertionPoint: true) == .paste)
    #expect(
      Insertion.method(
        role: role, editable: false, writableSelection: false, insertionPoint: true) == .manual)
  }
}

@Test @MainActor func aDeeplyNestedWritableBrowserEditorUsesPasteWithinItsWindow() {
  let nodes = (0...23).map { AXUIElementCreateApplication(pid_t(91000 + $0)) }
  let focus = Focus(pid: 8, window: nodes.last, field: nodes.first, selection: nil, secure: false)
  let target = Target(name: "Browser", bundle: "example.browser", focus: focus, anchor: nil)
  var parents = nodes.dropFirst().makeIterator()
  let web = target.isWebEditor(
    role: { node in
      if CFEqual(node, nodes[0]) { return kAXTextAreaRole }
      if CFEqual(node, nodes[22]) { return "AXWebArea" }
      return kAXGroupRole
    },
    parent: { _ in parents.next() })
  #expect(
    Insertion.method(
      role: kAXTextAreaRole, editable: nil, writableSelection: true, webEditor: web) == .paste)
}

@Test @MainActor func onlyElectronNeedsEditorPasteWhenThereIsNoWebRoleBeforeTheWindow() {
  let window = AXUIElementCreateApplication(91000)
  let field = AXUIElementCreateApplication(91001)
  let focus = Focus(pid: 8, window: window, field: field, selection: nil, secure: false)
  for electron in [true, false] {
    let target = Target(
      name: "Chat", bundle: "example.chat", focus: focus, anchor: nil, electron: electron)
    let web = target.isWebEditor(
      role: { CFEqual($0, window) ? kAXWindowRole : kAXTextAreaRole },
      parent: { node in
        if CFEqual(node, field) { return window }
        Issue.record("Looked beyond the target window")
        return nil
      })
    let method = Insertion.method(
      role: kAXTextAreaRole, editable: nil, writableSelection: true, webEditor: web)
    #expect(method == (electron ? .paste : .direct))
  }
}
