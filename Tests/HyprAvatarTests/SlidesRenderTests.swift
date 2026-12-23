import AppKit
import HyprAvatarControl
import PDFKit
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// Makes a real PDF in WebKit without a window. Run through scripts/check-avatar-stage.sh.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aTalkBecomesADocumentWithSearchableSlides() async throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  let lights = LightTable()
  let file = folder.appending(path: "talk.pdf")
  let deck = try DeckPlan(
    #"{"slides":[{"card":{"title":"Jahresplan","items":["Messe im Mai","Umzug"]},"shown":1,"focus":1,"say":"Hallo."},{"card":{"title":"Umsatz","chart":{"kind":"bars","values":[{"label":"Nord","value":4},{"label":"Süd","value":7}]}}}]}"#
  ).deck(pages: [], side: .right) { $0 }
  let talk = FilmTalk(
    deck: deck, stage: try StageState(light: "day", camera: .auto, lights: lights),
    voice: try spokenVoice(isSilent: true), lights: lights, addons: [:])
  let studio = FilmStudio(
    files: URL(filePath: try #require(files)), addons: folder, pictures: folder)
  var progress: [Double] = []
  try await studio.make(talk, nil, file) { progress.append($0) }

  #expect(progress == [0.5, 1])
  let read = try #require(PDFDocument(url: file))
  #expect(read.pageCount == 2)
  let first = try #require(read.page(at: 0)?.string)
  let second = try #require(read.page(at: 1)?.string)
  #expect(first.contains("Jahresplan") && first.contains("Umzug"), "\(first)")
  #expect(second.contains("Süd") && !second.contains("Umzug"), "\(second)")
}
