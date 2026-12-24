import Foundation
import HyprIPC
import HyprVoice
import Testing

@MainActor @Suite(.timeLimit(.minutes(1))) struct WordUsageTests {
  let dictionary = temporaryDictionary()
  var directory: URL { dictionary.deletingLastPathComponent() }
  var lua: URL { directory.appending(path: "config.lua") }
  var counts: URL { directory.appending(path: "word-usage.json") }

  private func setup() throws -> VoiceSetup {
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    let setup = VoiceSetup(dictionaryFile: dictionary)
    try setup.loadConfiguration(lua)
    return setup
  }

  private func prepare() throws -> VoiceSetup {
    let setup = try setup()
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "First", cloud: true))
    try setup.dictionary.save(
      VoiceWord(
        bundle: "*", spelling: "Coffee Shop",
        variants: ["Coffee Stop"], cloud: true))
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Local"))
    try setup.dictionary.save(VoiceWord(bundle: "*", spelling: "Star", cloud: true, favorite: true))
    return setup
  }

  private func dictate(_ voice: VoiceRuntime, text: String) async throws {
    voice.live = { audio, _, publish in
      for try await _ in audio { publish("First") }
      return text
    }
    try voice.hold(.start)
    try voice.hold(.stop)
    try await waitForVoice { voice.state.dictation.phase == .idle }
    #expect(voice.state.failure == nil)
  }

  private func check(_ expected: String, bundle: String = "private.app") async throws {
    let voice = runtime()
    let fresh = try setup()
    fresh.overrides.model = .groqTurbo
    voice.settings = fresh.effective
    let field = ContextField()
    field.bundle = bundle
    voice.target = field.target
    voice.cloudKey = { _ in "example" }
    voice.cloudSend = { request in
      let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
      #expect(body.contains("name=\"prompt\"\r\n\r\n\(expected)\r\n--"))
      return (Data(#"{"text":"Done"}"#.utf8), 200)
    }
    let inserted = Insertions()
    voice.insert = inserted.insert
    try await dictate(voice, text: "Preview")
    #expect(inserted.words == ["Done"])
    #expect(field.queries.isEmpty)
  }

  @Test func onlyOneUsePerInsertedDictationSurvivesRestartInThisApp() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    voice.settings = try prepare().effective
    voice.insert = { _, _ in false }
    voice.copy = { _ in true }
    try await dictate(voice, text: "Coffee Stop")
    try voice.execute(.copy)
    try voice.hold(.start)
    try voice.hold(.cancel)
    #expect(!FileManager.default.fileExists(atPath: counts.path))
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Coffee Stop, COFFEE SHOP! Local First2 _First.")
    try await check("Star, Coffee Shop, First")
    try await check("Star, First, Coffee Shop", bundle: "somewhere.else")
    try await dictate(voice, text: "First.")
    try await check("Star, First, Coffee Shop")
  }

  @Test func aLongerLocalPhraseDoesNotCountAnOverlappingCloudVariant() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let owner = try prepare()
    try owner.dictionary.save(VoiceWord(bundle: "*", spelling: "Coffee Stop Central"))
    let voice = runtime()
    voice.settings = owner.effective
    voice.insert = { _, text in
      #expect(text == "Coffee Stop Central")
      return true
    }
    try await dictate(voice, text: "Coffee Stop Central")
    try await check("Star, First, Coffee Shop")
  }

  @Test func revokedWordCannotBeCountedDuringDelivery() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    let owner = try prepare()
    voice.settings = owner.effective
    let block = try VoiceWord(bundle: "private.app", spelling: "Coffee Shop")
    voice.insert = { _, _ in
      do { try owner.dictionary.save(block) } catch { Issue.record(error) }
      return true
    }
    try await dictate(voice, text: "Coffee Stop")
    #expect(!FileManager.default.fileExists(atPath: counts.path))
    try owner.dictionary.remove(block)
    try await check("Star, First, Coffee Shop")
  }

  @Test func onlyPrivateCountsAreUsedAndDamagedFilesStayUntouched() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    voice.settings = try prepare().effective
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Secret Coffee Stop, Local")
    let fm = FileManager.default
    let original = try Data(contentsOf: counts)
    let stored = try JSONDecoder().decode([String: [String: UInt32]].self, from: original)
    #expect(stored.count == 1 && stored.values.first?.count == 1)
    for value in ["Coffee", "Local", "private.app", "Secret"] {
      #expect(!String(decoding: original, as: UTF8.self).contains(value))
    }
    #expect(try fm.attributesOfItem(atPath: counts.path)[.posixPermissions] as? Int == 0o600)
    try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
    try await check("Star, First, Coffee Shop")
    try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    for broken in [Data("{".utf8), Data(#"{"unexpected":{"word":9}}"#.utf8)] {
      try broken.write(to: counts)
      try await dictate(voice, text: "First")
      #expect(try Data(contentsOf: counts) == broken)
    }
  }

  @Test func aFullCounterFileAcceptsNoFurtherWord() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    voice.settings = try prepare().effective
    voice.insert = { _, _ in true }
    let keys = (0..<4095).map { Data(String(format: "%032d", $0).utf8).base64EncodedString() }
    let used = [keys[0]: Dictionary(uniqueKeysWithValues: keys.map { ($0, UInt32(1)) })]
    try JSONEncoder().encode(used).write(to: counts)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: counts.path)
    for word in ["First", "Star"] {
      try await dictate(voice, text: word)
      let saved = try JSONDecoder().decode(
        [String: [String: UInt32]].self, from: Data(contentsOf: counts))
      #expect(saved.values.reduce(0) { $0 + $1.count } == 4096)
    }
  }

  @Test func shadowingAWordDiscardsItsOldRankingEvenIfItReturns() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    let owner = try prepare()
    voice.settings = owner.effective
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Coffee Stop")
    try await check("Star, Coffee Shop, First")
    let local = try VoiceWord(bundle: "private.app", spelling: "Coffee Shop")
    try owner.dictionary.save(local)
    try owner.dictionary.remove(local)
    try await check("Star, First, Coffee Shop")
  }

  @Test func repairingTheDictionaryPrunesLuaGrantsRevokedWhileItWasInvalid() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let owner = try setup()
    try owner.dictionary.save(VoiceWord(bundle: "*", spelling: "First", cloud: true))
    let valid = try Data(contentsOf: dictionary)
    let rule = #"word("*", "Second", {}, {cloud=true})"#
    try rule.write(to: lua, atomically: true, encoding: .utf8)
    try owner.loadConfiguration(lua)
    let voice = runtime()
    voice.settings = owner.effective
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Second")
    try await check("Second, First")

    try Data("{".utf8).write(to: dictionary)
    try Data().write(to: lua)
    try owner.loadConfiguration(lua)
    try #require(owner.dictionary.invalid)
    try valid.write(to: dictionary)
    owner.dictionary.reload()
    try #require(!owner.dictionary.invalid)

    try rule.write(to: lua, atomically: true, encoding: .utf8)
    try await check("First, Second")
  }

  @Test func clearingUsageNeedsConfirmationAndPreservesSharingAndFavorites() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    let owner = try prepare()
    voice.settings = owner.effective
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Coffee Stop")
    try owner.offer(["voice.reset_usage"])
    owner.proposal = nil
    try await check("Star, Coffee Shop, First")
    try owner.offer(["voice.reset_usage"])
    #expect(owner.acceptChange())
    try await check("Star, First, Coffee Shop")
  }

  @Test func failedResetKeepsCountsAndDoesNotConfirmSuccess() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let owner = try prepare()
    let voice = runtime()
    voice.settings = owner.effective
    voice.insert = { _, _ in true }
    try await dictate(voice, text: "Coffee Stop")
    try owner.offer(["voice.reset_usage"])
    let fm = FileManager.default
    try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
    #expect(!owner.acceptChange())
    #expect(owner.proposal != nil)
    try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    try await check("Star, Coffee Shop, First")
  }

  @Test func clearingUsageExcludesDictationsAlreadyInFlight() async throws {
    defer { try? FileManager.default.removeItem(at: directory) }
    let voice = runtime()
    let owner = try prepare()
    voice.settings = owner.effective
    voice.insert = { _, _ in
      do { try owner.offer(["voice.reset_usage"]) } catch { Issue.record(error) }
      #expect(owner.acceptChange())
      return true
    }
    try await dictate(voice, text: "Coffee Stop")
    try await check("Star, First, Coffee Shop")
  }
}
