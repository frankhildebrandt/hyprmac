import HyprConfig
import Testing

@Test func theFailedTemplateIsExplainedInEveryLanguage() throws {
  try withCatalog("Voice") { bundle in
    let notice = "Could not create ~/.config/hyprvoice/config.lua."
    for language in [AppLanguage.de, .fr, .es, .it] {
      let text = AppText(language, bundle: bundle)(notice)
      #expect(text != notice)
      #expect(text.contains("~/.config/hyprvoice/config.lua"))
    }
  }
}
