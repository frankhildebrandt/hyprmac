import Foundation
import HyprIPC

package struct VoiceWord: Codable, Equatable, Sendable {
  let bundle: String
  let spelling: String
  let variants: [String]
  let cloud: Bool

  var phrases: Set<String> { Set(([spelling] + variants).map(VoiceProfile.vocabularyKey)) }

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

  static func validate(_ words: [VoiceWord]) throws {
    var seen: [String: Set<String>] = [:]
    for word in words {
      for phrase in word.phrases {
        guard seen[word.bundle, default: []].insert(phrase).inserted else {
          throw CommandError("Conflicting dictionary entries")
        }
      }
    }
  }

  /// Validate Lua types before LuaReader converts the fields to strings.
  static let declaration = #"""
    local function word(bundle, spelling, variants, options, ...)
      assert(type(bundle) == "string" and type(spelling) == "string" and select("#", ...) == 0)
      if variants == nil then variants = {} end
      if options == nil then options = {} end
      assert(type(variants) == "table" and type(options) == "table")
      local count = 0
      for i, value in pairs(variants) do
        assert(type(i) == "number" and i % 1 == 0 and i >= 1 and i <= #variants)
        assert(type(value) == "string")
        count = count + 1
      end
      assert(count == #variants)
      for key, value in pairs(options) do
        assert(key == "cloud" and type(value) == "boolean")
      end
      record("word")(bundle, spelling, options.cloud == true, unpack(variants))
    end
    """#
}

extension VoiceProfile {
  /// More specific spellings come first. An overridden phrase cannot carry a broader opt-in.
  mutating func add(_ word: VoiceWord) {
    guard vocabulary[Self.vocabularyKey(word.spelling)] == nil else { return }
    dictionaryWords.append(word.spelling)
    let phrases = word.phrases
    if word.cloud && phrases.allSatisfy({ vocabulary[$0] == nil }) {
      cloudWords.append(word.spelling)
    }
    for phrase in phrases where vocabulary[phrase] == nil { vocabulary[phrase] = word.spelling }
  }
}
