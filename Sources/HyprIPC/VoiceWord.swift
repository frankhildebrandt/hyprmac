import Foundation

package struct VoiceWordCommand: Sendable {
  package enum Sharing: String, CaseIterable { case local, cloud }

  package let word: VoiceWord
  package let remove: Bool

  package init(_ args: [String]) throws {
    if args.count == 3, args[0] == "voice.word.remove" {
      word = try VoiceWord(bundle: args[1], spelling: args[2])
      remove = true
    } else if args.count == 5, args[0] == "voice.word.set", args[3].utf8.count <= 1_048_576,
      let variants = try? JSONDecoder().decode([String].self, from: Data(args[3].utf8)),
      let sharing = Sharing(rawValue: args[4])
    {
      word = try VoiceWord(
        bundle: args[1], spelling: args[2], variants: variants, cloud: sharing == .cloud)
      remove = false
    } else {
      throw CommandError("Invalid dictionary request")
    }
  }
}

package struct VoiceWord: Codable, Hashable, Sendable {
  package let bundle: String
  package let spelling: String
  package let variants: [String]
  package let cloud: Bool
  package let favorite: Bool?

  package init(
    bundle: String, spelling: String, variants: [String] = [], cloud: Bool = false,
    favorite: Bool? = nil
  ) throws {
    guard bundle == "*" || bundle.wholeMatch(of: /[a-zA-Z0-9._-]{1,256}/) != nil,
      Self.valid(spelling), variants.allSatisfy(Self.valid)
    else { throw CommandError("Invalid dictionary entry") }
    self.bundle = bundle
    self.spelling = spelling
    self.variants = variants
    self.cloud = cloud
    self.favorite = favorite
  }

  package init(from decoder: any Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      bundle: fields.decode(String.self, forKey: .bundle),
      spelling: fields.decode(String.self, forKey: .spelling),
      variants: fields.decode([String].self, forKey: .variants),
      cloud: fields.decode(Bool.self, forKey: .cloud),
      favorite: fields.contains(.favorite) ? fields.decode(Bool.self, forKey: .favorite) : nil)
  }

  private static func valid(_ phrase: String) -> Bool {
    !phrase.isEmpty && phrase.count <= 128 && phrase.utf8.count <= 512
      && phrase == phrase.trimmingCharacters(in: .whitespaces)
      && phrase.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
  }
}
