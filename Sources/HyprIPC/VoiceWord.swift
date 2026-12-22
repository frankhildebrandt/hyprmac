import Foundation

package struct VoiceWordCommand: Sendable {
  package enum Sharing: String, CaseIterable { case local, cloud }

  package let word: VoiceWord
  package let remove: Bool

  package init(_ args: [String]) throws {
    guard args.dropFirst().allSatisfy({ $0.utf8.count <= 256 }) else {
      throw CommandError("Dictionary arguments exceed 256 bytes")
    }
    if args.count == 3, args[0] == "voice.word.remove" {
      word = try VoiceWord(bundle: args[1], spelling: args[2])
      remove = true
    } else if args.count == 5, args[0] == "voice.word.set",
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

package struct VoiceWord: Codable, Equatable, Sendable {
  package let bundle: String
  package let spelling: String
  package let variants: [String]
  package let cloud: Bool

  package init(
    bundle: String, spelling: String, variants: [String] = [], cloud: Bool = false
  ) throws {
    guard bundle == "*" || bundle.wholeMatch(of: /[a-zA-Z0-9._-]{1,256}/) != nil,
      Self.valid(spelling), variants.allSatisfy(Self.valid)
    else { throw CommandError("Invalid dictionary entry") }
    self.bundle = bundle
    self.spelling = spelling
    self.variants = variants
    self.cloud = cloud
  }

  package init(from decoder: any Decoder) throws {
    let fields = try decoder.container(keyedBy: CodingKeys.self)
    try self.init(
      bundle: fields.decode(String.self, forKey: .bundle),
      spelling: fields.decode(String.self, forKey: .spelling),
      variants: fields.decode([String].self, forKey: .variants),
      cloud: fields.decode(Bool.self, forKey: .cloud))
  }

  private static func valid(_ phrase: String) -> Bool {
    !phrase.isEmpty && phrase.count <= 128 && phrase.utf8.count <= 512
      && phrase == phrase.trimmingCharacters(in: .whitespaces)
      && phrase.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
  }
}
