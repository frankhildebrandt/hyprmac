import Foundation
import HyprIPC
import Synchronization

@testable import HyprAvatarApp

/// Answers like the tools of OpenAI Sound. Nothing reaches the network.
final class FakeSound: Sendable {
  struct Call: Sendable {
    let tool: String
    /// Only the texts among the arguments.
    let arguments: [String: String]
  }

  private struct State {
    var calls: [Call] = []
    var pending = 0
    var refusal: String?
    var voices: [(String, String)] = []
    var gate: DispatchSemaphore?
  }

  static let task = "audiogen_0123456789abcdef0123456789abcdef"
  static let created = "voice_new"
  static let address = "https://files.example/sound.wav"
  private let state = Mutex(State())

  var calls: [Call] { state.withLock { $0.calls } }
  /// How often the sound is not ready yet.
  var pending: Int {
    get { state.withLock { $0.pending } }
    set { state.withLock { $0.pending = newValue } }
  }
  var refusal: String? {
    get { state.withLock { $0.refusal } }
    set { state.withLock { $0.refusal = newValue } }
  }
  var voices: [(String, String)] {
    get { state.withLock { $0.voices } }
    set { state.withLock { $0.voices = newValue } }
  }
  var gate: DispatchSemaphore? {
    get { state.withLock { $0.gate } }
    set { state.withLock { $0.gate = newValue } }
  }

  func call(_ tool: String, _ arguments: Message) throws -> Message {
    let call = Call(tool: tool, arguments: arguments.compactMapValues { $0 as? String })
    let (refusal, gate, isPending) = state.withLock {
      $0.calls.append(call)
      let isRender = tool == "sound.extend_audio" || tool == "sound.get_audio_result"
      let isPending = isRender && $0.pending > 0
      if isPending { $0.pending -= 1 }
      return ($0.refusal, $0.gate, isPending)
    }
    _ = gate?.wait(timeout: .now() + 20)
    if let refusal { return ["content": [Self.text(refusal)], "isError": true] }
    switch tool {
    case "sound.list_voices":
      let list = voices.map { ["voice_id": $0.0, "description": $0.1] }
      return ["content": [], "structuredContent": ["voices": list, "next_after": NSNull()]]
    case "sound.create_voice":
      return ["content": [], "structuredContent": ["voice_id": Self.created]]
    default:
      let receipt = Self.text("Task ID: " + Self.task)
      let file: Message = [
        "type": "resource_link", "mimeType": "audio/wav",
        "_meta": ["openai/downloadUrl": Self.address],
      ]
      return ["content": isPending ? [receipt] : [file, receipt]]
    }
  }

  /// The file behind the address: a second of a loud tone.
  static var file: Data {
    let loud = withUnsafeBytes(of: Int16(9000).littleEndian, Array.init)
    return wav(Data((0..<2000).flatMap { _ in loud }), channels: 2, rate: 1000)
  }

  static func wav(_ samples: Data, channels: Int, rate: Int) -> Data {
    var file = Recording(samples: samples, rate: rate).wav
    file[22] = UInt8(channels)
    return file
  }

  private static func text(_ text: String) -> Message { ["type": "text", "text": text] }
}
