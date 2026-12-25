import Foundation
import HyprAvatarControl
import HyprIPC
import Synchronization

/// Has sentences spoken and listens to them. The stage and all films share one booth.
final class VoiceBooth: Sendable {
  let work: Mutex<VoiceWork>
  private let send: VoiceDesk.Transport
  private let sound: SoundTool
  private let listen: VoiceDesk.Listener
  /// The smallest plan of ElevenLabs refuses more sentences at once.
  private let elevenTurns = DispatchSemaphore(value: 2)
  /// Few at once and after everything else, so that a slower Mac still draws at full speed.
  private let ears = OperationQueue()

  init(
    limit: Int, send: @escaping VoiceDesk.Transport, sound: @escaping SoundTool,
    listen: @escaping VoiceDesk.Listener
  ) {
    work = Mutex(VoiceWork(limit: limit))
    (self.send, self.sound, self.listen) = (send, sound, listen)
    ears.maxConcurrentOperationCount = 2
    ears.qualityOfService = .utility
  }

  /// Send the sentence, unless nobody waits for it any more or it is already on its way.
  func speak(_ part: Part) {
    let turns = part.voice.service == .elevenLabs ? elevenTurns : nil
    turns?.wait()
    let isDone = attempt(part)
    turns?.signal()
    if !isDone { speak(part) }
  }

  /// The answer tells whether the sentence needs no other try.
  private func attempt(_ part: Part) -> Bool {
    guard let key = work.withLock({ $0.begin(part) }) else { return true }
    let result = Result { try record(part, key: key) }
    guard work.withLock({ $0.end(part, result) }) else { return false }
    if case .success = result { hear(part) }
    return true
  }

  private func record(_ part: Part, key: String) throws -> Recording {
    guard let service = part.voice.service else {
      return try SoundVoice.recording(of: part.line, by: part.voice, sound: sound, load: send)
    }
    let (body, status) = try send(part.voice.request(for: part.line, key: key))
    return try service.recording(from: body, status: status)
  }

  /// Without a usable key the reason tells what is missing.
  func elevenVoices() throws -> [OwnVoice] {
    let service = VoiceService.elevenLabs
    switch work.withLock({ $0.keys[service] }) {
    case .known(let key): return try ElevenAccount.voices(key: key, send: send)
    case .requested: throw service.failure("macOS still asks whether the app may read the key")
    case .unreadable(let reason): throw service.failure(reason)
    case nil:
      throw service.failure("There is no key. avatar.voice.connect asks the user for one.")
    }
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
