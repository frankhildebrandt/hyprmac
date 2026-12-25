import HyprIPC
import HyprVoice
import Testing

@Test func aPhraseBecomesTheSoundsAGermanSpeakerMayUse() throws {
  let axo = try ActivationPhrase("Hey Axo")
  #expect(axo.text == "Hey Axo")
  #expect(axo.sounds.contains("HH AY1 AE1 K S OW1"))
  #expect(axo.sounds.contains("HH EY1 AA1 K S AO1"))
  #expect(axo.sounds.contains("HH AY1 K S OW1"))
  let computer = ActivationPhrase.standard
  #expect(computer.text == "Hey Computer")
  #expect(computer.sounds.contains("HH AY1 K AH0 M P Y UW1 T ER0"))
  #expect(try ActivationPhrase("Hallo Küche").sounds.contains("HH AA1 L OW1 K Y UW1 HH AH0"))
  #expect(try ActivationPhrase("Hey Schröder").sounds.contains("HH EY1 SH R ER1 D ER0"))
}

@Test func caseSpacingAndDoubledLettersDoNotChangeTheSounds() throws {
  let phrase = try ActivationPhrase("  hey   COMPUTTER ")
  #expect(phrase.sounds == ActivationPhrase.standard.sounds)
  #expect(phrase.text == "hey COMPUTTER")
}

@Test func aLongPhraseKeepsAManageableNumberOfVariants() throws {
  let phrase = try ActivationPhrase("Guten Morgen lieber Computer")
  #expect((1...128).contains(phrase.sounds.count))
  #expect(Set(phrase.sounds).count == phrase.sounds.count)
}

@Test(arguments: [
  "", "Computer", "Hey Jo", "Hey R2D2", "Hey, Axo!", "Привет Аксо", "a b c d e f g",
])
func aPhraseThatWouldMisfireOrCannotBeSpokenIsRefused(_ text: String) {
  #expect(throws: CommandError.self) { try ActivationPhrase(text) }
}
