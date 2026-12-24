import Foundation
import HyprDictation
import HyprIPC

/// A desktop service in its own directory and the link that HyprVoice opens to it.
@MainActor final class DesktopLink {
  let service: DictationService
  let link: VoiceLink
  private let directory = Endpoint.desktop.directory(session: UUID())

  init(_ access: DictationAccess) async throws {
    service = try DictationService(directory: directory, access: access, verify: { _ in true })
    link = try await VoiceLink.connect(
      directory: directory, rightOption: false, verify: { _ in true })
  }

  func close() {
    link.close()
    service.stop()
    try? FileManager.default.removeItem(at: directory)
  }
}
