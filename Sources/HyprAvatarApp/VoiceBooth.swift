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

  /// Send the sentence, unless nobody waits for it any more or it is already on its way.
  func speak(_ part: Part) {
    guard let key = work.withLock({ $0.begin(part) }) else { return }
    let result = Result {
      let (body, status) = try send(part.voice.request(for: part.line, key: key))
      return try part.voice.service.recording(from: body, status: status)
    }
    guard work.withLock({ $0.end(part, result) }) else { return speak(part) }
    if case .success = result { hear(part) }
  }

  func hear(_ part: Part) { ears.addOperation { [self] in time(part) } }

  /// Without the times the subtitles stay an estimate.
  private func time(_ part: Part) {
    guard let recording = work.withLock({ $0.listen(to: part) }) else { return }
    var heard: [HeardWord] = []
    do { heard = try listen(recording, part.voice.language) } catch {
      NSLog("Word times: %@", error.localizedDescription)
    }
    let words = WordTimes.of(part.line.text, heard: heard, pauses: recording.pauses)
    work.withLock { $0.hear(words, in: recording, of: part) }
  }
}
