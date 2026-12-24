import Foundation
import HyprDictation

struct LiveEvent {
  private typealias Object = [String: Any]
  private let fields: Object
  let type: String

  static func next(from socket: any LiveConnection) async throws -> LiveEvent {
    let data = try await socket.receive()
    try Task.checkCancellation()
    guard let fields = try JSONSerialization.jsonObject(with: Data(data.utf8)) as? Object,
      let type = fields["type"] as? String
    else { throw VoiceFailure.service }
    switch type {
    case "error", "conversation.item.input_audio_transcription.failed":
      let code = (fields["error"] as? Object)?["code"] as? String
      throw code == "invalid_api_key" ? VoiceFailure.key : VoiceFailure.service
    case "session.updated":
      guard let session = fields["session"] as? Object,
        session["type"] as? String == "transcription",
        let audio = session["audio"] as? Object, let input = audio["input"] as? Object,
        let format = input["format"] as? Object, format["type"] as? String == "audio/pcm",
        format["rate"] as? Int == VoiceModel.openaiLive.sampleRate,
        let speech = input["transcription"] as? Object,
        speech["model"] as? String == LiveSpeech.model,
        input["turn_detection"] == nil || input["turn_detection"] is NSNull
      else { throw VoiceFailure.service }
    default: break
    }
    return LiveEvent(fields: fields, type: type)
  }

  /// A socket carries one turn. An acknowledgement and a matching completion are both required.
  static func transcript(
    from socket: any LiveConnection, partial: @Sendable (String) -> Void
  ) async throws -> String {
    var item: String?
    var preview = ""
    var committed = false
    var final: String?
    while true {
      let event = try await next(from: socket)
      switch event.type {
      case "input_audio_buffer.committed", "conversation.item.input_audio_transcription.delta",
        "conversation.item.input_audio_transcription.completed":
        guard let id = event.fields["item_id"] as? String, !id.isEmpty, item == nil || id == item
        else { throw VoiceFailure.service }
        item = id
      default: continue
      }
      switch event.type {
      case "input_audio_buffer.committed": committed = true
      case "conversation.item.input_audio_transcription.delta":
        guard let delta = event.fields["delta"] as? String,
          delta.utf8.count <= DictationText.byteLimit - preview.utf8.count
        else { throw VoiceFailure.service }
        preview += delta
        partial(preview)
      default:
        guard let text = event.fields["transcript"] as? String,
          text.utf8.count <= DictationText.byteLimit
        else { throw VoiceFailure.service }
        final = text
      }
      if committed, let final { return final }
    }
  }
}
