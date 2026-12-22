import HyprConfig
import SwiftUI

struct KeyPreferences: View {
  let text: AppText
  @Environment(\.dismiss) private var dismiss
  @State private var key = ""
  @State private var pasteMonitor: Any?
  @State private var invalidPaste = false
  @FocusState private var editing: Bool
  @State private var busy = false
  @State private var failed = false

  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Label(text("OpenAI key"), systemImage: "key").font(.title2.bold())
      Text(
        verbatim: text(
          "Saved in your Mac’s keychain. OpenAI API sends audio on release. GPT-Live-Transcribe streams as you speak."
        )
      )
      .fixedSize(horizontal: false, vertical: true)
      HStack {
        SecureField(text("API key"), text: $key)
          .focused($editing).privacySensitive().textFieldStyle(.roundedBorder)
          .onChange(of: key) { invalidPaste = false }
        Button(action: paste) {
          Text(verbatim: text("Paste"))
        }.help("⌘V")
      }
      if invalidPaste {
        Text(verbatim: text("Copy a single API key and try again.")).foregroundStyle(.orange)
      }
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
    .onAppear {
      editing = true
      pasteMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
        guard VoiceKey.isPaste(event.charactersIgnoringModifiers, flags: event.modifierFlags)
        else { return event }
        let repeated = event.isARepeat
        let handled = MainActor.assumeIsolated {
          guard editing, !busy else { return false }
          if !repeated { paste() }
          return true
        }
        return handled ? nil : event
      }
    }
    .onDisappear {
      if let pasteMonitor { NSEvent.removeMonitor(pasteMonitor) }
      pasteMonitor = nil
      key = ""
    }
  }

  private func paste() {
    failed = false
    do {
      key = try VoiceKey.pasted(from: .general)
      invalidPaste = false
    } catch {
      invalidPaste = true
    }
    editing = true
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
