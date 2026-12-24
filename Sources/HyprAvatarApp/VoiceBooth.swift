import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// Has sentences spoken and listens to them. The stage and all films share one booth.
final class VoiceBooth: Sendable {
  let work: Mutex<VoiceWork>
  private let send: VoiceDesk.Transport
  private let listen: VoiceDesk.Listener
  /// Few at once and after everything else, so that a slower Mac still draws at full speed.
  private let ears = OperationQueue()

  init(
    limit: Int, send: @escaping VoiceDesk.Transport, listen: @escaping VoiceDesk.Listener
  ) {
    work = Mutex(VoiceWork(limit: limit))
    (self.send, self.listen) = (send, listen)
    ears.maxConcurrentOperationCount = 2
    ears.qualityOfService = .utility
  }

  /// Send the sentence, unless the order does not need it any more or somebody else has sent it.
  func speak(_ part: Part, for order: UUID) {
    guard let key = work.withLock({ $0.begin(part, for: order) }) else { return }
    let result = Result {
      let (body, status) = try send(part.voice.request(for: part.line, key: key))
      return try part.voice.service.recording(from: body, status: status)
    }
    work.withLock { $0.end(part, result) }
    guard let recording = try? result.get() else { return }
    ears.addOperation { [self] in time(recording, of: part) }
  }

  /// Without the times the subtitles stay an estimate.
  private func time(_ recording: Recording, of part: Part) {
    var heard: [HeardWord] = []
    do { heard = try listen(recording, part.voice.language) } catch {
      NSLog("Word times: %@", error.localizedDescription)
    }
    let words = WordTimes.of(part.line.text, heard: heard, pauses: recording.pauses)
    work.withLock { $0.hear(words, in: part) }
  }
}
