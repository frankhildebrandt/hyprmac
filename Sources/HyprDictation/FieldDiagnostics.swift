import HyprIPC

/// Only allow bounded metadata across the private channel and into the local history.
package struct FieldReport: Codable, Sendable {
  struct BundleID: RawRepresentable, Codable {
    let rawValue: String

    init?(rawValue: String) {
      guard rawValue.isBundleID else { return nil }
      self.rawValue = rawValue
    }
  }

  enum Role: String, Codable {
    case textField = "AXTextField"
    case textArea = "AXTextArea"
    case comboBox = "AXComboBox"
    case group = "AXGroup"
    case webArea = "AXWebArea"
    case staticText = "AXStaticText"
    case button = "AXButton"
    case window = "AXWindow"
    case other
  }

  enum Context: String, Codable {
    case notRequested, noCaret, selection, startOfField, ineligible, focusChanged
    case metadataUnavailable, disabled, invalidLength, selectionChanged, protectedField, notEditable
    case timeout, unavailable, filtered, read
  }

  enum Check: String, Codable {
    case captured, missingField, missingWindow, protectedField, matched, background, restored
    case unavailable, appChanged, windowChanged, fieldChanged, selectionChanged
  }

  enum Method: String, Codable { case direct, manual, paste, menu, shortcut }

  enum Confirmation: String, Codable {
    case confirmed, noCaret, unchanged, unexpectedCaret, focusChanged
  }

  enum Issue: String, Codable {
    case accessibility, disconnected, expired, desktopRefused, typing, focusNotRestored
    case notEditable, noInsertionMethod, directWriteFailed, focusChanged
    case clipboardReadFailed, clipboardTooLarge, clipboardWriteFailed, clipboardChanged
    case menuRejected, shortcutFailed, unconfirmed
  }

  var bundle: BundleID?
  var role: Role?
  var context = Context.notRequested
  var focus: Check?
  var webEditor: Bool?
  var editable: Bool?
  var writableSelection: Bool?
  var insertionPoint: Bool?
  var method: Method?
  var issue: Issue?
  var axError: Int32?
  var confirmation: Confirmation?
  var checks = 0
}

/// The original target and its copies share observations for just one attempt.
@MainActor package final class FieldDiagnostics {
  package internal(set) var report = FieldReport()

  package init() {}

  package func lostAccess() { report.issue = .accessibility }
  package func disconnected() { report.issue = .disconnected }

  package func track(_ target: Target) -> Target {
    var target = target
    target.diagnostics = self
    observe(target)
    return target
  }

  package func observe(_ target: Target) {
    if target.focus.secure {
      report.focus = .protectedField
    } else {
      report.bundle = FieldReport.BundleID(rawValue: target.bundle)
      if target.identified {
        report.focus = .captured
      } else {
        report.focus = target.focus.window == nil ? .missingWindow : .missingField
      }
    }
  }
}

extension Target {
  /// Describe only the attributes already needed for choosing the insertion method.
  package func insertion(
    role: String, editable: Bool?, writableSelection: Bool, webEditor: Bool, insertionPoint: Bool
  ) -> Insertion {
    let method = Insertion.method(
      role: role, editable: editable, writableSelection: writableSelection, webEditor: webEditor,
      insertionPoint: insertionPoint)
    if let diagnostics {
      diagnostics.report.role = FieldReport.Role(rawValue: role) ?? .other
      diagnostics.report.webEditor = webEditor
      diagnostics.report.editable = editable
      diagnostics.report.writableSelection = writableSelection
      diagnostics.report.insertionPoint = insertionPoint
      switch method {
      case .direct: diagnostics.report.method = .direct
      case .paste: diagnostics.report.method = .paste
      case .manual:
        diagnostics.report.method = .manual
        diagnostics.report.issue = editable == false ? .notEditable : .noInsertionMethod
      }
    }
    return method
  }
}
