import HyprIPC

extension VoiceWord {
  var phrases: Set<String> { Set(([spelling] + variants).map(VoiceProfile.vocabularyKey)) }

  static func validate(_ words: [VoiceWord]) throws {
    if conflict(in: words) != nil { throw CommandError("Conflicting dictionary entries") }
  }

  /// The first word with a phrase that an earlier one already has.
  static func conflict(in words: [VoiceWord]) -> Int? {
    var seen: [String: Set<String>] = [:]
    return words.firstIndex { word in
      word.phrases.contains { !seen[word.bundle, default: []].insert($0).inserted }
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
        assert((key == "cloud" or key == "favorite") and type(value) == "boolean")
      end
      record("word")(bundle, spelling, options.cloud == true, options.favorite == true, unpack(variants))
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
      cloudEntries.append(word)
    }
    for phrase in phrases where vocabulary[phrase] == nil { vocabulary[phrase] = word.spelling }
  }
}
