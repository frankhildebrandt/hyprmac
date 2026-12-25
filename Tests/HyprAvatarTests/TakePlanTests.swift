import HyprAvatarControl
import HyprIPC
import Testing

@Test(arguments: [
  ("/tmp/test.mov", "test"), ("/tmp/Über uns, Teil 2.MOV", "uber-uns-teil-2"),
  ("/tmp/…!.mov", "recording"), ("/tmp/axo.mov", "axo-2"), ("/tmp/lamp.mov", "lamp-3"),
])
func aRecordingGetsAnUnusedIDFromItsFile(_ file: String, _ id: String) throws {
  let plan = try TakePlan(#"{"file":"\#(file)"}"#)
  #expect(plan.id(avoiding: ["lamp", "lamp-2"]) == id)
}

@Test func aVeryLongFileNameStillGivesAValidIDAndName() throws {
  let plan = try TakePlan(#"{"file":"/tmp/\#(String(repeating: "word ", count: 40)).mov"}"#)
  let id = plan.id(avoiding: [])
  #expect(plan.name.count == 60)
  #expect(try AvatarCommand.validated(["avatar.use", id]) == .use)
}

@Test func aChosenIDAndNameStay() throws {
  let plan = try TakePlan(#"{"file":"/tmp/a.mov","id":"lamp","name":"The talk"}"#)
  #expect(plan.id(avoiding: ["lamp"]) == "lamp" && plan.name == "The talk")
}
