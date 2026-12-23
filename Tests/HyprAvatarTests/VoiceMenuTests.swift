import AppKit
import HyprAvatarControl
import HyprConfig
import Testing

@testable import HyprAvatarApp

@MainActor @Test func theMenuOffersEveryChoiceAndMarksTheCurrentOne() throws {
  let voice = try VoicePatch(#"{"model":"gemini-3.8-flash-tts","voice":"Puck"}"#)
    .applied(to: Voice("de-DE-Chirp3-HD-Kore"))
  let menu = NSMenu()
  VoiceMenu(text: AppText(.de), voice: voice) { title, choice in
    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
    item.representedObject = choice
    return item
  }.fill(menu)
  let entries = menu.items.compactMap(\.submenu?.items)
  let marked = entries.map { $0.filter { $0.state == .on }.map(\.title) }
  #expect(marked == [["Gemini 3.8 Flash"], ["Deutsch (Deutschland)"], ["Puck"]])
  let choices = entries.joined().compactMap { $0.representedObject as? String }
  #expect(choices.count == VoiceModel.offered.count + VoiceList.languages.count + 30)
  for choice in choices { _ = try VoicePatch(choice) }
}
