import Foundation
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

@Test func aFilmOfTheOpenTalkOnlyNeedsItsFile() throws {
  let plan = try FilmPlan(#"{"file":"/tmp/talk.mp4"}"#)
  #expect(plan.file == "/tmp/talk.mp4" && plan.deck == nil && !plan.replace)
  #expect(plan.format == FilmFormat(width: 1920, height: 1080, fps: 30))
}

@Test func aFilmCanBeUprightAndBringItsOwnTalk() throws {
  let plan = try FilmPlan(
    #"{"file":"/tmp/a.MP4","width":1080,"height":1920,"fps":60,"replace":true,"deck":{"slides":[{"card":{"title":"a"}}]}}"#
  )
  #expect(plan.format == FilmFormat(width: 1080, height: 1920, fps: 60))
  #expect(plan.replace && plan.deck != nil)
}

@Test func aPDFShowsTheSlidesInsteadOfAFilm() throws {
  let plan = try FilmPlan(#"{"file":"/tmp/Talk.PDF","deck":{"file":"/tmp/talk.md"}}"#)
  #expect(plan.format == nil && plan.deck != nil)
}

@Test(arguments: [
  "{}", #"{"file":"talk.mp4"}"#, #"{"file":"/tmp/talk.mov"}"#, #"{"file":"/tmp/a.mp4","fps":5}"#,
  #"{"file":"/tmp/a.mp4","fps":29.97}"#, #"{"file":"/tmp/a.mp4","width":1921}"#,
  #"{"file":"/tmp/a.mp4","height":8000}"#, #"{"file":"/tmp/a.mp4","deck":{}}"#,
  #"{"file":"/tmp/a.mp4","deck":"talk"}"#, #"{"file":"/tmp/a.mp4","size":1}"#,
  #"{"file":"/tmp/a.pdf","fps":30}"#, #"{"file":"/tmp/a.pdf","width":1920}"#,
])
func anImpossibleFilmIsRejected(_ json: String) {
  #expect(throws: CommandError.self) { try AvatarCommand.validated(["avatar.film.export", json]) }
}

/// The talk of a film needs the same preparation as one that is opened.
@Test func theTalkOfAFilmBringsItsFiles() {
  let args = [
    "avatar.film.export",
    #"{"file":"/tmp/a.mp4","deck":{"slides":[{"file":"/tmp/b.png","say":"Hallo."}]}}"#,
  ]
  #expect(AvatarCommand.files(args) == ["/tmp/b.png"] && AvatarCommand.mayBringFiles(args))
  let pages = ["avatar.film.export", #"{"file":"/tmp/a.mp4","deck":{"file":"/tmp/talk.pdf"}}"#]
  #expect(AvatarCommand.document(pages) == "/tmp/talk.pdf")
}

@Test func theTalkOfAFilmCanBeAMarkdownFile() throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".md")
  try "# Hallo\n\n# Ende".write(to: file, atomically: true, encoding: .utf8)
  defer { try? FileManager.default.removeItem(at: file) }
  let args = try TalkFile.expanded([
    "avatar.film.export", #"{"file":"/tmp/a.mp4","fps":24,"deck":{"file":"\#(file.path)"}}"#,
  ])
  let plan = try FilmPlan(args[1])
  #expect(plan.format?.fps == 24)
  #expect(try plan.deck?.deck(pages: [], side: .right) { $0 }.slides.count == 2)
}
