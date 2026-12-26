/// A new diagnostic code from another build must not turn a valid reply into a disconnect.
struct FieldFeedback: Codable, Sendable {
  let value: FieldReport?

  init(_ value: FieldReport) { self.value = value }

  init(from decoder: Decoder) { value = try? FieldReport(from: decoder) }

  func encode(to encoder: Encoder) throws { try value?.encode(to: encoder) }
}

extension FieldDiagnostics {
  var feedback: FieldFeedback { FieldFeedback(report) }

  func receive(_ feedback: FieldFeedback?) {
    guard let received = feedback?.value else { return }
    let bundle = report.bundle
    report = received
    if let bundle { report.bundle = bundle }
  }
}
