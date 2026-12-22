import HyprConfig
import SwiftUI

struct KeyPreferences: View {
  let text: AppText
  @Environment(\.dismiss) private var dismiss
  @State private var key = ""
  @State private var busy = false
  @State private var failed = false

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Label(text("OpenAI key"), systemImage: "key").font(.title2.bold())
      Text(
        verbatim: text(
          "Saved in your Mac’s keychain. Selecting OpenAI sends completed recordings to OpenAI.")
      )
      .fixedSize(horizontal: false, vertical: true)
      SecureField(text("API key"), text: $key)
        .privacySensitive().textFieldStyle(.roundedBorder)
      if failed {
        Text(verbatim: text("Could not update the keychain.")).foregroundStyle(.orange)
      }
      HStack {
        Button(role: .destructive) {
          change(remove: true)
        } label: {
          Text(verbatim: text("Remove key"))
        }
        Spacer()
        Button {
          dismiss()
        } label: {
          Text(verbatim: text("Cancel"))
        }
        Button {
          change(remove: false)
        } label: {
          Text(verbatim: text("Save key"))
        }
        .buttonStyle(.borderedProminent).disabled(key.isEmpty)
      }
    }
    .disabled(busy).padding(24).frame(width: 440)
  }

  private func change(remove: Bool) {
    let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
    key = ""
    busy = true
    Task {
      do {
        try await Task.detached {
          if remove { try VoiceKey.remove() } else { try VoiceKey.save(value) }
        }.value
        dismiss()
      } catch {
        busy = false
        failed = true
      }
    }
  }
}
