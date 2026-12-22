import HyprConfig
import SwiftUI

extension VoiceSetup {
  package func apiNotice(for model: VoiceModel) -> String? {
    guard let notice = model.apiNotice(text) else { return nil }
    let config = effective
    guard contextBundles.contains(where: { config.context(for: $0) == .cloud }) else {
      return notice
    }
    return notice + " " + text("In approved apps, this can include text before the cursor.")
  }
}

extension FieldContext {
  func title(_ text: AppText) -> String {
    switch self {
    case .off: text("Off")
    case .local: text("Local only")
    case .cloud: text("Allow cloud")
    }
  }

  func notice(_ text: AppText) -> String {
    switch self {
    case .off: text("HyprVoice leaves existing text unread. Dictionary rules still apply.")
    case .local:
      text("Apple Dictation can use names from up to 500 characters before the cursor on this Mac.")
    case .cloud:
      text(
        "Your speech provider can receive up to 500 characters before the cursor, including words marked local only in your dictionary. In a browser, this applies to all sites."
      )
    }
  }
}

struct ContextNotice: View {
  let setup: VoiceSetup
  let mode: FieldContext?
  let bundle: String
  private var effective: FieldContext { mode ?? setup.settings.profile(for: bundle).context }
  private var text: AppText { setup.text }

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(verbatim: text("This rule stays in effect for the entire app until you change it."))
      Text(verbatim: effective.notice(text))
        .foregroundStyle(effective == .cloud ? Color.orange : .secondary)
      if setup.contexts.invalid {
        Text(verbatim: text("Field context is off. Check ~/.hyprvoice/field-context.json."))
          .foregroundStyle(.red)
      } else if setup.contextSaveFailed {
        Text(verbatim: text("Rule not saved. Check the current selection and try again."))
          .foregroundStyle(.red)
      }
    }.fixedSize(horizontal: false, vertical: true)
  }
}
