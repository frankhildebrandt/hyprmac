import HyprAvatarControl
import HyprIPC
import Testing

@Test(arguments: [
  ["avatar.status"], ["avatar.scene.set", #"{"ambient":0.4}"#], ["avatar.scene.reset"],
  ["avatar.light", "stage"], ["avatar.gesture", "wave"], ["avatar.move", "-1.5", "2"],
  ["avatar.turn", "-90"], ["avatar.camera", "half"], ["avatar.camera", "auto"], ["avatar.activate"],
  ["avatar.reload"],
  ["avatar.quit"], ["avatar.use", "robot"], ["avatar.prop.set", #"{"id":"lamp"}"#],
  ["avatar.prop.list"], ["avatar.prop.remove", "lamp"],
  ["avatar.prop.call", "lamp", "switch", "{}"],
  ["avatar.addon.list"], ["avatar.addon.install", "/tmp/lamp"], ["avatar.addon.remove", "lamp"],
  ["avatar.picture"],
])
func validAvatarCommandsAreAccepted(_ args: [String]) throws {
  #expect(try AvatarCommand.validated(args).rawValue == args[0])
}

@Test(arguments: [
  [], ["avatar.dance"], ["avatar.status", "now"], ["avatar.gesture", "fly"],
  ["avatar.move", "6", "0"], ["avatar.move", "0"], ["avatar.move", "nan", "0"],
  ["avatar.turn", "400"], ["avatar.camera", "back"], ["avatar.light", "two words"],
  ["avatar.scene.set", "{}"], ["avatar.prop.set", "{}"], ["avatar.use", "../robot"],
  ["avatar.prop.call", "lamp", "switch", "on"], ["avatar.addon.install", "lamp"],
  ["avatar.addon.remove", "axo"],
])
func invalidAvatarCommandsAreRejected(_ args: [String]) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(args) }
}
