import HyprIPC
import HyprVoice
import Testing

@Test @MainActor func playbackProposalsNeedConfirmationAndResetToTheLatestLua() throws {
  let setup = VoiceSetup()
  setup.settings = try config("app('chat', {playback='off'})")
  try setup.offer(["voice.preference", "playback", "pause"])
  #expect(setup.effective.profile(for: "chat").playback == .off)
  setup.acceptChange()
  #expect(setup.effective.profile(for: "chat").playback == .pause)
  #expect(setup.effective.profile(for: "mail").playback == .pause)
  try setup.offer(["voice.preference", "playback_volume", "0.35"])
  #expect(setup.effective.profile(for: "chat").playbackVolume == 0.4)
  setup.acceptChange()
  setup.settings = try config("option('playback_volume', 0.15)")
  #expect(setup.effective.profile(for: "mail").playbackVolume == 0.35)
  #expect(setup.overrides.active)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "chat").playback == .lower)
  #expect(setup.effective.profile(for: "chat").playbackVolume == 0.15)
  #expect(!setup.overrides.active)
  for (key, value) in [
    ("playback", "toggle"), ("playback_volume", "40"), ("playback_volume", "nan"),
  ] {
    #expect(throws: CommandError.self) { try setup.offer(["voice.preference", key, value]) }
    #expect(setup.proposal == nil)
  }
}

@Test func playbackVolumeMustBeAFiniteFractionForEveryApp() throws {
  for value in ["-0.01", "1.01", "40", "'nan'", "'inf'", "'quiet'"] {
    #expect(throws: CommandError.self) { try config("app('chat', {playback_volume = \(value)})") }
  }
  for value in [0.0, 1.0] {
    let profile = try config("option('playback_volume', \(value))").profile(for: "chat")
    #expect(profile.playbackVolume == value)
  }
  #expect(throws: CommandError.self) { try config("option('playback','toggle')") }
}

@Test func luaSelectsPlaybackForTheTargetAppAndDefaultsToFortyPercent() throws {
  let defaults = try config("").profile(for: "editor")
  let settings = try config(
    """
    option("playback", "lower")
    option("playback_volume", 0.4)
    app("chat", { playback = "pause" })
    app("music", { playback = "off" })
    app("mail", { playback_volume = 0.25 })
    """)
  #expect(settings.profile(for: "editor") == defaults)
  #expect(defaults.playback == .lower)
  #expect(defaults.playbackVolume == 0.4)
  #expect(settings.profile(for: "chat").playback == .pause)
  #expect(settings.profile(for: "music").playback == .off)
  #expect(settings.profile(for: "mail").playbackVolume == 0.25)
  #expect(settings.profile(for: "mail").playback == .lower)
}

@Test @MainActor func theAudioPageIsSelectableAndUsesLuaUntilOverridden() throws {
  let setup = VoiceSetup()
  setup.settings = try config("option('playback', 'off') option('playback_volume', 0.3)")
  setup.page = try #require(VoicePage(rawValue: "audio"))
  #expect(setup.effective.profile(for: "").playback == .off)
  #expect(!setup.overrides.active)
  setup.overrides.playback = .lower
  #expect(setup.effective.profile(for: "").playbackVolume == 0.3)
  setup.overrides.playbackVolume = 0.55
  #expect(setup.effective.profile(for: "chat").playbackVolume == 0.55)
  setup.resetOverrides()
  #expect(setup.effective.profile(for: "").playback == .off)
  #expect(setup.effective.profile(for: "").playbackVolume == 0.3)
}
