import HyprIPC

/// A voice that all offered models share.
package struct Speaker: Sendable {
  package let name: String
  package let isFemale: Bool
  let character: String

  private init(_ name: String, _ isFemale: Bool, _ character: String) {
    (self.name, self.isFemale, self.character) = (name, isFemale, character)
  }

  package static let all = [
    Self("Achernar", true, "soft"), Self("Aoede", true, "breezy"), Self("Autonoe", true, "bright"),
    Self("Callirrhoe", true, "easy-going"), Self("Despina", true, "smooth"),
    Self("Erinome", true, "clear"), Self("Gacrux", true, "mature"), Self("Kore", true, "firm"),
    Self("Laomedeia", true, "upbeat"), Self("Leda", true, "youthful"),
    Self("Pulcherrima", true, "forward"), Self("Sulafat", true, "warm"),
    Self("Vindemiatrix", true, "gentle"), Self("Zephyr", true, "bright"),
    Self("Achird", false, "friendly"), Self("Algenib", false, "gravelly"),
    Self("Algieba", false, "smooth"), Self("Alnilam", false, "firm"),
    Self("Charon", false, "informative"), Self("Enceladus", false, "breathy"),
    Self("Fenrir", false, "excitable"), Self("Iapetus", false, "clear"),
    Self("Orus", false, "firm"), Self("Puck", false, "upbeat"),
    Self("Rasalgethi", false, "informative"), Self("Sadachbia", false, "lively"),
    Self("Sadaltager", false, "knowledgeable"), Self("Schedar", false, "even"),
    Self("Umbriel", false, "easy-going"), Self("Zubenelgenubi", false, "casual"),
  ]
}

/// Everything that can be chosen for the voice of the figure.
package enum VoiceList {
  /// The languages of Chirp 3 HD. The Gemini models know them and many more.
  package static let languages = [
    "ar-XA", "bg-BG", "bn-IN", "cmn-CN", "cs-CZ", "da-DK", "de-DE", "el-GR", "en-AU", "en-GB",
    "en-IN", "en-US", "es-ES", "es-US", "et-EE", "fi-FI", "fr-CA", "fr-FR", "gu-IN", "he-IL",
    "hi-IN", "hr-HR", "hu-HU", "id-ID", "it-IT", "ja-JP", "kn-IN", "ko-KR", "lt-LT", "lv-LV",
    "ml-IN", "mr-IN", "nb-NO", "nl-BE", "nl-NL", "pa-IN", "pl-PL", "pt-BR", "ro-RO", "ru-RU",
    "sk-SK", "sl-SI", "sr-RS", "sv-SE", "sw-KE", "ta-IN", "te-IN", "th-TH", "tr-TR", "uk-UA",
    "ur-IN", "vi-VN", "yue-HK",
  ]

  static let directions =
    "Write directions into the text of avatar.say or of say in a slide: [whispering] lasts until the next one, [] returns to the usual style. "
    + "Sounds stand where they happen: <laugh>, <chuckle>, <sigh>, <gasp>, <breath>, <cough>, <short pause>, <long pause>, in English for every language. "
    + "Subtitles show neither. Other models leave them out."

  package static var message: Message {
    [
      "models": VoiceProvider.allCases.flatMap(\.models).map {
        [
          "model": $0.rawValue, "prompt": $0.prompt, "followsDirections": $0.followsDirections,
        ] as Message
      },
      "voices": Speaker.all.map {
        ["voice": $0.name, "gender": $0.isFemale ? "female" : "male", "character": $0.character]
      },
      "languages": languages, "directions": directions,
    ]
  }
}
