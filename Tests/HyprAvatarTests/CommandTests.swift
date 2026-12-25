import HyprAvatarControl
import HyprIPC
import Testing

@Test(arguments: [
  ["avatar.status"], ["avatar.scene.set", #"{"ambient":0.4}"#], ["avatar.scene.reset"],
  ["avatar.light", "stage"], ["avatar.gesture", "wave"], ["avatar.mood", "curious"],
  ["avatar.effect", "confetti"],
  ["avatar.say", "Hello there."], ["avatar.silence"], ["avatar.voice.key"],
  ["avatar.voice.connect", "elevenlabs"],
  ["avatar.voice.list"], ["avatar.voice.set", #"{"voice":"Puck"}"#],
  ["avatar.microphone", "on"], ["avatar.microphone", "off"], ["avatar.microphone", "toggle"],
  ["avatar.mirror", "on"], ["avatar.mirror", "off"], ["avatar.mirror", "toggle"],
  ["avatar.console", "on"], ["avatar.console", "off"], ["avatar.console", "toggle"],
  ["avatar.move", "-1.5", "2"],
  ["avatar.turn", "-90"], ["avatar.camera", "half"], ["avatar.camera", "auto"], ["avatar.activate"],
  ["avatar.reload"],
  ["avatar.quit"], ["avatar.use", "robot"], ["avatar.prop.set", #"{"id":"lamp"}"#],
  ["avatar.prop.list"], ["avatar.prop.remove", "lamp"],
  ["avatar.prop.call", "lamp", "switch", "{}"], ["avatar.prop.call", "Lamp_1", "switch", "{}"],
  ["avatar.addon.list"], ["avatar.notice.set", #"{"title":"Tea"}"#],
  ["avatar.notice.remove", "tea"], ["avatar.addon.install", "/tmp/lamp"],
  ["avatar.addon.remove", "lamp"],
  ["avatar.take.import", #"{"file":"/tmp/talk.mov","id":"talk","name":"My talk"}"#],
  ["avatar.take.import", #"{"file":"/tmp/talk.mov","language":"de-DE"}"#],
  ["avatar.take.transcript", "talk"],
  ["avatar.addon.call", "robot", "glow", "{}"],
  ["avatar.picture"], ["avatar.photo.set", #"{"file":"/tmp/bay.jpg","zoom":1.5}"#],
  ["avatar.photo.set", #"{"x":0.2}"#], ["avatar.photo.remove"],
  ["avatar.display.set", #"{"file":"/tmp/one.png","side":"left"}"#], ["avatar.display.remove"],
  ["avatar.deck.open", #"{"file":"/tmp/talk.pdf"}"#], ["avatar.deck.go", "next"],
  ["avatar.deck.close"], ["avatar.film.export", #"{"file":"/tmp/talk.mp4"}"#],
  ["avatar.film.cancel"], ["avatar.watch", "tea"], ["avatar.watch", "off"],
])
func validAvatarCommandsAreAccepted(_ args: [String]) throws {
  #expect(try AvatarCommand.validated(args).rawValue == args[0])
}

@Test(arguments: [
  [], ["avatar.dance"], ["avatar.status", "now"], ["avatar.gesture", "fly"],
  ["avatar.mood", "hangry"],
  ["avatar.effect", "rain"], ["avatar.silence", "now"], ["avatar.say", "[laut]"],
  ["avatar.microphone"], ["avatar.microphone", "loud"], ["avatar.mirror"],
  ["avatar.mirror", "left"], ["avatar.console"],
  ["avatar.console", "open"], ["avatar.voice.connect", "sk_secret"],
  ["avatar.watch"], ["avatar.watch", "octo/tea"],
  ["avatar.move", "6", "0"], ["avatar.move", "0"], ["avatar.move", "nan", "0"],
  ["avatar.turn", "400"], ["avatar.camera", "back"], ["avatar.light", "two words"],
  ["avatar.scene.set", "{}"], ["avatar.prop.set", "{}"], ["avatar.use", "../robot"],
  ["avatar.prop.call", "lamp", "switch", "on"], ["avatar.addon.install", "lamp"],
  ["avatar.take.import", "{}"], ["avatar.take.import", #"{"file":"talk.mov"}"#],
  ["avatar.take.import", #"{"file":"/tmp/talk.mov","id":"axo"}"#],
  ["avatar.take.import", #"{"file":"/tmp/talk.mov","language":"German"}"#],
  ["avatar.take.import", #"{"file":"/tmp/talk.mov","id":"My talk"}"#],
  ["avatar.addon.remove", "axo"], ["avatar.photo.set", "{}"],
  ["avatar.addon.call", "Robot_1", "glow", "{}"], ["avatar.prop.set", #"{"id":"left","addon":7}"#],
  ["avatar.photo.set", #"{"file":"bay.jpg"}"#],
  ["avatar.photo.set", #"{"file":7}"#], ["avatar.photo.set", #"{"zoom":0.5}"#],
  ["avatar.photo.set", #"{"file":"/tmp/bay.jpg","blur":1}"#],
])
func invalidAvatarCommandsAreRejected(_ args: [String]) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(args) }
}

@Test func anUnknownChoiceNamesTheKnownOnes() {
  let error = #expect(throws: CommandError.self) {
    try AvatarCommand.validated(["avatar.console", "open"])
  }
  #expect(error?.message == "Expected mode as one of on, off, toggle")
}
