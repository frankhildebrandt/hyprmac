import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@Test func theConfigurationNamesProjectsToWatch() throws {
  let settings = try AvatarSettings.read(
    from: #"""
      watch("tea", { github = { "octo/tea", "octo/cup" } })
      watch("cake", { github = { "octo/cake" } })
      """#)
  #expect(settings.watches.map(\.name) == ["tea", "cake"])
  #expect(settings.watches.first?.repositories == ["octo/tea", "octo/cup"])
}

@Test(arguments: [
  (#"watch("tea", {})"#, "github"), (#"watch("tea", { github = {} })"#, "github"),
  (#"watch("tea", { github = "octo/tea" })"#, "github"),
  (#"watch("tea", { github = { "tea" } })"#, "octo/tea"),
  (#"watch("tea", { github = { "octo/tea) { id }" } })"#, "octo/tea"),
  (#"watch("tea", { github = { "octo/tea", "ann/tea" } })"#, "two repositories of the same name"),
  (#"watch("tea", { gitlab = { "octo/tea" } })"#, "gitlab"),
  (#"watch("green tea", { github = { "octo/tea" } })"#, "Expected a name"),
  (#"watch("off", { github = { "octo/tea" } })"#, "Expected a name"),
  (#"watch("tea")"#, "Expected watch(name, { ... })"),
  (
    #"watch("tea", { github = { "octo/tea" } }) watch("tea", { github = { "octo/cup" } })"#,
    "Two watches have the same name"
  ),
])
func aFaultyProjectNamesItsFault(_ source: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try AvatarSettings.read(from: source) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}

/// The file may hold keys, and everybody can read the error.
@Test(arguments: [
  #"watch("secret word", { github = { "octo/tea" } })"#,
  #"watch("tea", { github = { "secret" } })"#,
  #"watch("tea", { github = { "octo/secret", "ann/secret" } })"#,
])
func aFaultyProjectRepeatsNoValue(_ source: String) {
  let error = #expect(throws: CommandError.self) { try AvatarSettings.read(from: source) }
  #expect(error?.message.contains("secret") == false)
}
