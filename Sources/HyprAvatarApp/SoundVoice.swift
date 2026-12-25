import Foundation
import HyprAvatarControl
import HyprIPC

/// Calls one of the tools of OpenAI Sound, which belongs to ChatGPT.
typealias SoundTool = @Sendable (_ tool: String, _ arguments: Message) throws -> Message

/// OpenAI Sound speaks with voices that the user has described in words. It uses the plan of ChatGPT.
enum SoundVoice {
  /// The voice is a recording of its own, and both together may last three minutes.
  private static let limit = 140.0
  /// The seconds per character. With more time the voice invents words to fill it.
  private static let pace = 0.055
  /// The silence before the first word. Without it the voice may begin with a word of its own.
  private static let start = 0.1
  /// The seconds between two looks at a sound that is not ready.
  private static let interval = 2.0
  private static let patience = Duration.seconds(180)

  /// Order the sentence once and wait for its file. A failed order is never repeated here, because it may have cost
  /// something.
  static func recording(
    of line: Line, by voice: Voice, sound: SoundTool, load: VoiceDesk.Transport
  ) throws -> Recording {
    let deadline = ContinuousClock.now + patience
    var answer = try checked(sound("sound.extend_audio", order(for: line, by: voice)))
    while true {
      if let address = address(in: answer) {
        let (file, status) = try load(URLRequest(url: address, timeoutInterval: 60))
        guard status == 200 else { throw failure("The file is missing, error \(status)") }
        return try Recording(wav: file).trimmed
      }
      guard let task = task(in: answer) else { throw failure("The answer holds no sound") }
      guard ContinuousClock.now < deadline else { throw failure("No answer in time") }
      Thread.sleep(forTimeInterval: interval)
      answer = try checked(sound("sound.get_audio_result", ["task_id": task]))
    }
  }

  static func order(for line: Line, by voice: Voice) -> Message {
    let text = script(of: line, in: voice.language)
    let end = Self.start + min(max(Double(text.count) * pace, 1), limit)
    let language = Locale(identifier: "en").localizedString(forIdentifier: voice.language)
    return [
      "voice_id": voice.speaker,
      "caption": [
        "description": ["Clean, dry, close-miked speech.", voice.style].compactMap(\.self)
          .joined(separator: " "),
        "language": language ?? voice.language,
      ],
      "seconds": tenths(end + 0.4),
      "transcript": [
        [
          "start": Self.start, "end": tenths(end),
          "text": (line.direction.map { "[\($0)] " } ?? "") + text,
        ] as Message
      ],
    ]
  }

  /// Directions and sounds stand in square brackets. Those of the text itself must not become directions.
  private static func script(of line: Line, in language: String) -> String {
    let text = line.script.replacing("[", with: "(").replacing("]", with: ")")
      .replacing(/<([A-Za-z][A-Za-z \-]+)>/) { "[\($0.1)]" }
    return SpokenNumbers(language: language).words(for: text)
  }

  private static func tenths(_ seconds: Double) -> Double { (seconds * 10).rounded(.up) / 10 }

  /// A refusal comes as an ordinary answer with a text.
  static func checked(_ answer: Message) throws -> Message {
    guard answer["isError"] as? Bool == true else { return answer }
    throw failure(texts(in: answer).first ?? "Error")
  }

  static func failure(_ reason: String) -> CommandError {
    CommandError("OpenAI Sound: " + reason.prefix(300))
  }

  static func texts(in answer: Message) -> [String] {
    content(of: answer).compactMap { $0["text"] as? String }
  }

  private static func address(in answer: Message) -> URL? {
    let file = content(of: answer).first { $0["mimeType"] as? String == "audio/wav" }
    let address = (file?["_meta"] as? Message)?["openai/downloadUrl"] as? String
    return address.flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
  }

  private static func task(in answer: Message) -> String? {
    texts(in: answer).lazy
      .compactMap { $0.firstMatch(of: /(?:ag|audiogen)_[a-f0-9]{32}/).map { String($0.output) } }
      .first
  }

  private static func content(of answer: Message) -> [Message] {
    answer["content"] as? [Message] ?? []
  }
}
