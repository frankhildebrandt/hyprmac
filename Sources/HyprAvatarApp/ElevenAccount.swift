import Foundation
import HyprAvatarControl
import HyprIPC

/// The voices that the user has collected at ElevenLabs. Reading them costs nothing.
enum ElevenAccount {
  /// The most that ElevenLabs returns at once.
  private static let pageSize = 100

  static func voices(key: String, send: VoiceDesk.Transport) throws -> [OwnVoice] {
    var (list, next) = ([OwnVoice](), String?.none)
    repeat {
      let request = try VoiceService.elevenLabs.request(address(of: next), key: key, patience: 20)
      let (body, status) = try send(request)
      let page = try VoiceService.message(VoiceService.elevenLabs.accepted(body, status))
      guard let voices = page?["voices"] as? [Message] else {
        throw VoiceService.elevenLabs.failure("The answer holds no voices")
      }
      list += voices.compactMap(OwnVoice.init(eleven:))
      let following = page?["has_more"] as? Bool == true ? page?["next_page_token"] as? String : nil
      next = following == next ? nil : following
    } while next != nil
    return list
  }

  private static func address(of page: String?) -> String {
    var address = URLComponents()
    (address.scheme, address.host, address.path) = ("https", "api.elevenlabs.io", "/v2/voices")
    address.queryItems = [URLQueryItem(name: "page_size", value: String(pageSize))]
    if let page { address.queryItems?.append(URLQueryItem(name: "next_page_token", value: page)) }
    return address.string ?? ""
  }
}

extension OwnVoice {
  private static let labels = ["gender", "age", "accent", "language", "use_case"]

  /// The labels tell agents which voice fits a figure.
  fileprivate init?(eleven voice: Message) {
    guard let id = voice["voice_id"] as? String, Voice.isEleven(id) else { return nil }
    let labels = voice["labels"] as? Message ?? [:]
    let words = [voice["description"] as? String] + Self.labels.map { labels[$0] as? String }
    self.init(
      id: id, name: voice["name"] as? String,
      description: words.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", "))
  }
}
