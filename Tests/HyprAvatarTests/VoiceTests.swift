import Foundation
import HyprAvatarControl
import HyprIPC
import Security
import Testing

@testable import HyprAvatarApp

@Test func aRecordingSurvivesItsFileAndNeighboursArePaused() throws {
  let short = Recording.silence(0.5)
  let long = Recording.silence(1.5)
  let read = try Recording(wav: short.wav)
  #expect(read == short && read.seconds == 0.5)
  #expect(Recording.joined([short, long], pause: 0.45)?.seconds == 2.45)
  #expect(Recording.joined([], pause: 1) == nil)
}

@Test func unknownPartsOfAFileAreSkippedAndDamagedOnesRejected() throws {
  let wav = Recording.silence(0.2).wav
  let list = Data("LIST".utf8) + Data([3, 0, 0, 0]) + Data("abc".utf8) + Data([0])
  #expect(try Recording(wav: wav.prefix(12) + list + wav.dropFirst(12)).seconds == 0.2)
  for broken in [Data(), Data("RIFF".utf8), wav.prefix(20), Data(repeating: 7, count: 80)] {
    #expect(throws: CommandError.self) { try Recording(wav: broken) }
  }
}

@Test func aSentenceIsSentToGoogleWithoutTheKeyInItsAddress() throws {
  let request = try Voice("de-DE-Chirp3-HD-Kore").request(for: "Guten Tag.", key: "secret")
  #expect(request.url?.absoluteString == "https://texttospeech.googleapis.com/v1/text:synthesize")
  #expect(request.value(forHTTPHeaderField: "X-Goog-Api-Key") == "secret")
  let content = try #require(request.httpBody)
  let body = try JSONSerialization.jsonObject(with: content) as? NSDictionary
  #expect(
    body == [
      "input": ["text": "Guten Tag."],
      "voice": ["languageCode": "de-DE", "name": "de-DE-Chirp3-HD-Kore"],
      "audioConfig": ["audioEncoding": "LINEAR16"],
    ])
}

@Test(arguments: ["Kore", "", "de-DE-", "de-DE-Kore?x", "de-DE-Chirp3 HD"])
func aVoiceNeedsItsFullName(_ name: String) {
  #expect(throws: CommandError.self) { try Voice(name) }
}

@Test func realLengthsReplaceTheUsualPace() {
  let long =
    "Heute zeige ich euch, was die neue Bühne alles kann, und warum es beim Erklären so viel Spaß macht, wenn die Bilder mitlaufen."
  let speech = Speech(
    "Hallo! \(long)", after: nil, lengths: ["Hallo!": 1, Line(stringLiteral: long): 10])
  #expect(speech.phrases.count == 3)
  #expect(speech.phrases[0].start == 0 && speech.phrases[0].end == 1)
  #expect(abs(speech.phrases[1].start - 1.45) < 1e-9 && abs(speech.seconds - 11.45) < 1e-9)
}

@Test func everySentenceIsSpokenOnceAndThenKept() throws {
  let google = FakeGoogle()
  let desk = try spokenVoice(google)
  try desk.prepare(["Eins. Zwei. Eins."], patience: .seconds(10))
  try desk.prepare(["Zwei."], patience: .seconds(10))
  #expect(google.texts == ["Eins.", "Zwei."])
  let sound = try #require(desk.sound(of: "Eins. Zwei. Eins."))
  #expect(abs(sound.seconds - 2.4) < 1e-6 && desk.lengths == ["Eins.": 0.5, "Zwei.": 0.5])
  #expect(desk.sound(of: "Drei.") == nil)
  desk.use(try Voice("de-DE-Chirp3-HD-Puck"))
  #expect(desk.lengths.isEmpty)
}

/// A talk may be longer than what the desk keeps of earlier ones.
@Test func aLongTalkKeepsAllItsSentences() throws {
  let google = FakeGoogle()
  let desk = VoiceDesk(
    limit: 2500, send: { try google.send($0) }, sound: FakeSound().call, listen: { _, _ in [] })
  desk.use(try Voice("de-DE-Chirp3-HD-Kore"))
  desk.unlock([.cloud: "secret"])
  let talk = ["Eins. Zwei. Drei. Vier."]
  try desk.prepare(talk, patience: .seconds(10))
  #expect(!desk.lacks(talk))
  try desk.prepare(talk, patience: .seconds(10))
  #expect(google.requests.count == 4)
  for text in ["Neu.", "Noch eins.", "Moment."] {
    try desk.prepare([text], patience: .seconds(10))
    #expect(!desk.lacks(talk) && !desk.lacks([text]), "a client may still repeat its request")
  }
  try desk.prepare(["Schluss."], patience: .seconds(10))
  #expect(desk.lacks(talk) && !desk.lacks(["Schluss."]))
}

@Test func aSentenceThatFailedIsStillMissing() throws {
  let google = FakeGoogle()
  let desk = try spokenVoice(google)
  google.answer(403)
  try desk.prepare(["Eins."], patience: .seconds(10))
  #expect(desk.lacks(["Eins."]) && desk.failure != nil)
  google.answer(200)
  try desk.prepare(["Eins."], patience: .seconds(10))
  #expect(!desk.lacks(["Eins."]) && desk.lacks(["Eins. Zwei."]))
}

@Test func withoutAKeyOrAVoiceNothingIsSent() throws {
  let google = FakeGoogle()
  let desk = try spokenVoice(google)
  desk.unlock([:])
  try desk.prepare(["Eins."], patience: .zero)
  desk.unlock([.cloud: "secret"])
  desk.use(nil)
  try desk.prepare(["Eins."], patience: .zero)
  #expect(google.requests.isEmpty)
}

@Test func aFailureStopsTheRestAndTheNextTryStartsAgain() throws {
  let google = FakeGoogle()
  let desk = try spokenVoice(google)
  google.answer(403, after: 0.05)
  let text = (1...60).map { "Satz \($0)." }.joined(separator: " ")
  try desk.prepare([text], patience: .seconds(10))
  #expect(desk.failure == "Google: API key not valid." && google.requests.count < 30)
  google.answer(200)
  try desk.prepare(["Satz 1."], patience: .seconds(10))
  #expect(desk.failure == nil && desk.sound(of: "Satz 1.") != nil)
}

@Test func aSlowVoiceAsksForAnotherTryAndGoesOnMeanwhile() throws {
  let google = FakeGoogle()
  let desk = try spokenVoice(google)
  google.answer(200, after: 0.3)
  #expect(throws: CommandError.self) { try desk.prepare(["Eins."], patience: .zero) }
  try desk.prepare(["Eins."], patience: .seconds(10))
  #expect(google.requests.count == 1)
}

@MainActor @Test func theFigureSpeaksAloudAndTheWordsFollowTheSound() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  let result = try await fixture.call("avatar.say", ["text": "Guten Tag. Bis bald."])
  let reply = try #require(result["result"] as? Message)
  #expect(reply["seconds"] as? Double == 2.35)
  #expect(fixture.shown.last?.speech?.phrases.map(\.end) == [1, 2.35])
  let sound = try #require(fixture.sounds.last ?? nil)
  #expect(try Recording(wav: sound).seconds == 2.35)
  try fixture.runtime.execute(["avatar.silence"])
  #expect(fixture.sounds.count == 2 && fixture.sounds[1] == nil)
}

@MainActor @Test func subtitlesFollowTheWordsThatWereHeard() async throws {
  let fixture = try speaking(
    FakeGoogle(),
    listen: { _, _ in
      [
        HeardWord(text: "guten", span: Span(start: 0, end: 0.7)),
        HeardWord(text: "tag", span: Span(start: 0.7, end: 1)),
      ]
    })
  defer { fixture.close() }
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(fixture.shown.last?.speech?.phrases.first?.words?.map(\.start) == [0, 0.7])
}

/// The recording waits for nobody, and it does not play again when the words are there at last.
@MainActor @Test func theFigureSpeaksOnceWhileTheListenerIsStillBusy() async throws {
  let release = DispatchSemaphore(value: 0)
  defer { release.signal() }
  let fixture = try speaking(
    FakeGoogle(),
    listen: { _, _ in
      release.wait()
      return []
    })
  defer { fixture.close() }
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(fixture.sounds.count == 1 && fixture.sounds.first != .some(nil))
  let phrase = try #require(fixture.shown.last?.speech?.phrases.first)
  #expect(phrase.words == nil && phrase.end == 1)
}

/// A slower Mac speaks in time, only its subtitles stay an estimate.
@Test func theVoiceDoesNotWaitForASlowListener() throws {
  let release = DispatchSemaphore(value: 0)
  defer { release.signal() }
  let google = FakeGoogle()
  let desk = VoiceDesk(
    send: { try google.send($0) }, sound: FakeSound().call,
    listen: { _, _ in
      release.wait()
      return []
    })
  desk.use(try Voice("de-DE-Chirp3-HD-Kore"))
  desk.unlock([.cloud: "secret"])
  let start = ContinuousClock.now
  try desk.prepare(["Guten Tag."], patience: .seconds(10))
  #expect(ContinuousClock.now - start < .seconds(2))
  #expect(desk.words.isEmpty && desk.sound(of: "Guten Tag.")?.seconds == 1)
}

@MainActor @Test func aTalkHasItsWholeVoiceBeforeItBegins() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  let deck: Message = [
    "autoplay": true,
    "slides": [
      ["card": ["title": "a"], "say": "Guten Tag."],
      ["card": ["title": "b"], "say": "Und jetzt Schluss."],
    ],
  ]
  let reply = try await fixture.call("avatar.deck.open", ["deck": deck])["result"] as? Message
  #expect(google.texts == ["Guten Tag.", "Und jetzt Schluss."])
  #expect(reply?["seconds"] as? Double == (1 + 1.2 + 1.8 + 1.2 + 5).rounded())
  try fixture.runtime.execute(["avatar.deck.go", "next"])
  #expect(fixture.shown.last?.speech?.seconds == 1.8 && fixture.sounds.count == 2)
}

@MainActor @Test func withoutSoundTheFigureStillSpeaksWithSubtitles() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  google.answer(403)
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(fixture.shown.last?.speech != nil && fixture.sounds == [nil])
  let voice = try fixture.runtime.execute(["avatar.status"])["voice"] as? Message
  #expect(voice?["error"] as? String == "Google: API key not valid.")
  #expect(voice?["voice"] as? String == "Kore" && voice?["hasKey"] as? Bool == true)
}

/// Google explains at length that an API is not enabled yet.
@MainActor @Test func aLongReasonOfGoogleStillReachesTheStage() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  google.answer(403, because: String(repeating: "Enable the API. ", count: 25))
  fixture.runtime.tryVoice("Hallo!", problem: "The voice does not work")
  #expect(await eventually { fixture.shown.last?.notices?.isEmpty == false })
  let notice = try #require(fixture.shown.last?.notices?.first)
  #expect(notice.kind == .error && notice.title == "The voice does not work")
  #expect(notice.text?.hasPrefix("Google: Enable the API.") == true)
  #expect(notice.text?.count == Notice.textLimit)
}

@Test func theVoiceFollowsTheConfiguration() throws {
  let off = try AvatarSettings.read(from: #"option("voice", "off")"#)
  #expect(off.voice() == nil)
  #expect(
    try AvatarSettings.read(from: #"option("language", "it")"#).voice()
      == Voice("it-IT-Chirp3-HD-Kore"))
  #expect(throws: CommandError.self) { try AvatarSettings.read(from: #"option("voice", "Kore")"#) }
}

@MainActor @Test func theKeyIsEnteredOnTheMacAndNeverInACommand() throws {
  let fixture = try RuntimeFixture()
  defer { fixture.close() }
  try fixture.runtime.start()
  try fixture.runtime.execute(["avatar.voice.key"])
  #expect(fixture.actions == [.askForVoiceKey])
  #expect(throws: CommandError.self) {
    try fixture.runtime.execute(["avatar.voice.key", "secret"])
  }
}

@MainActor @Test func aKeyInTheConfigurationUnlocksTheVoiceAtOnce() async throws {
  let google = FakeGoogle()
  let config = #"option("voice", "de-DE-Chirp3-HD-Kore")"#
  let fixture = try RuntimeFixture(
    config: config + "\n" + #"option("voice_key", "from-lua")"#, google: google)
  defer { fixture.close() }
  try fixture.runtime.start()
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(google.keys == ["from-lua"])
  fixture.runtime.useVoiceKey("entered", for: .cloud)
  _ = try await fixture.call("avatar.say", ["text": "Bis bald."])
  #expect(google.keys.last == "from-lua")
  let status = try Wire.encode(fixture.runtime.execute(["avatar.status"]))
  #expect(!status.contains("from-lua"))

  try fixture.write(config)
  try fixture.runtime.execute(["avatar.reload"])
  _ = try await fixture.call("avatar.say", ["text": "Noch da?"])
  #expect(google.keys.last == "entered")
}

@MainActor
@Test(arguments: [
  #"option("voice_key", "AIzaSyExample-Key_1234567890)"#,
  #"option("voice_key", "AQ.Example-Key_1234567890)"#,
  "option(\"voice_key\", AIzaSyExample-Key_1234567890)",
  #"option("voice_key", "AIzaSyExample-Key_1234567890 ")"#,
])
func aFaultyConfigurationDoesNotRevealTheKey(_ config: String) throws {
  let fixture = try RuntimeFixture(config: config + "\n")
  defer { fixture.close() }
  try fixture.runtime.start()
  let error = try fixture.runtime.execute(["avatar.status"])["configError"] as? String
  #expect(error != nil && error?.contains("Example") == false, "\(error ?? "")")
}

@Test(arguments: ["", "two words", "schlüssel", String(repeating: "a", count: 513)])
func aKeyIsOnePrintableWord(_ key: String) {
  #expect(throws: CommandError.self) { try VoiceKeychain.validated(key) }
}

@Test func onlyAMissingEntryOfTheKeychainMeansThatThereIsNoKey() throws {
  #expect(try VoiceKeychain.key(errSecItemNotFound, nil) == nil)
  #expect(try VoiceKeychain.key(errSecSuccess, Data("secret".utf8)) == "secret")
  #expect(throws: CommandError.self) { try VoiceKeychain.key(errSecUserCanceled, nil) }
  let damaged = #expect(throws: CommandError.self) {
    try VoiceKeychain.key(errSecSuccess, Data("two words".utf8))
  }
  #expect(damaged?.message.contains("two words") == false)
}

/// The app must not ask for a new key if one is stored that it only cannot read.
@MainActor @Test func aKeyThatCannotBeReadIsNamedAndNotMissing() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  let runtime = fixture.runtime
  runtime.useVoiceKey(nil, for: .cloud)
  #expect(runtime.lacksVoiceKey)
  runtime.useVoiceKey(.unreadable("Keychain: denied"), for: .cloud)
  #expect(!runtime.lacksVoiceKey)
  let voice = try #require(try runtime.execute(["avatar.status"])["voice"] as? Message)
  #expect(voice["error"] as? String == "Keychain: denied" && voice["hasKey"] as? Bool == false)
  runtime.tryVoice("Hallo!", problem: "The voice does not work")
  #expect(await eventually { fixture.shown.last?.notices?.isEmpty == false })
  #expect(fixture.shown.last?.notices?.first?.text == "Keychain: denied")
  #expect(fixture.shown.last?.speech == nil && google.requests.isEmpty)
  runtime.useVoiceKey("secret", for: .cloud)
  #expect((try runtime.execute(["avatar.status"])["voice"] as? Message)?["error"] == nil)
}

/// macOS may answer long after the user has entered another key in the menu.
@MainActor @Test func aLateAnswerOfTheKeychainDoesNotReplaceAnEnteredKey() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  let runtime = fixture.runtime
  runtime.useVoiceKey(.requested, for: .cloud)
  runtime.useVoiceKey("entered", for: .cloud)
  runtime.keychainAnswered("old", for: .cloud)
  _ = try await fixture.call("avatar.say", ["text": "Guten Tag."])
  #expect(google.keys == ["entered"])
  runtime.useVoiceKey(.requested, for: .cloud)
  runtime.keychainAnswered("stored", for: .cloud)
  _ = try await fixture.call("avatar.say", ["text": "Bis bald."])
  #expect(google.keys.last == "stored")
}

@MainActor @Test func aVoiceThatDoesNotAnswerInTimeIsNamedOnTheStage() async throws {
  let google = FakeGoogle()
  let fixture = try speaking(google)
  defer { fixture.close() }
  google.answer(200, after: 1)
  fixture.runtime.tryVoice(
    "Hallo!", problem: "The voice does not work", patience: .milliseconds(50))
  #expect(await eventually { fixture.shown.last?.notices?.isEmpty == false })
  let notice = try #require(fixture.shown.last?.notices?.first)
  #expect(notice.text == "The voice did not answer in time. Try again later.")
  #expect(fixture.shown.last?.speech == nil)
}
