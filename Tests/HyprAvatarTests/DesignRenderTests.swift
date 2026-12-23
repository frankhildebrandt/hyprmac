import AppKit
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]
private let example = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../Examples/avatar-addons/nordlicht").standardized

/// An installed design on a stage without a window. Run through scripts/check-avatar-stage.sh.
@MainActor private final class Wardrobe {
  let stage: StageView
  private let directory = FileManager.default.temporaryDirectory.appending(
    path: "design-" + UUID().uuidString)
  private var store: AddonStore

  init() throws {
    store = AddonStore(directory.appending(path: "installed"))
    _ = try store.load()
    stage = StageView(
      files: URL(filePath: try #require(files)), addons: directory.appending(path: "installed"))
  }

  /// A design whose titles use this font.
  func install(font: Data?) throws {
    let folder = directory.appending(path: "acme")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let manifest =
      ##"{"format":1,"id":"acme","name":"Acme","kind":"design","prompt":"Acme","design":{"colors":["#e30613"]\##(font == nil ? "" : #","boldFont":"Bold.ttf""#)}}"##
    try manifest.write(to: folder.appending(path: "addon.json"), atomically: true, encoding: .utf8)
    try font?.write(to: folder.appending(path: "Bold.ttf"))
    try install(folder)
  }

  func install(_ folder: URL) throws { try store.add(store.take(folder)) }

  /// The opening slide of a talk in this design.
  func page(_ id: String) async throws -> SlidePage {
    var state = try StageState(light: "day", camera: .auto, lights: LightTable())
    try state.apply(["avatar.use", id], lights: LightTable(), addons: store.addons)
    stage.show(state)
    while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
    let slide = try DisplayPatch(#"{"card":{"title":"Strom aus Wind"}}"#).applied(
      to: nil, sources: [], side: .right)
    return try await stage.page(slide, in: state.design?.look)
  }

  func close() { try? FileManager.default.removeItem(at: directory) }
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theExampleDesignPutsItsLogoOnAWhiteSlide() async throws {
  let wardrobe = try Wardrobe()
  defer { wardrobe.close() }
  try wardrobe.install(example)
  let page = try await wardrobe.page("nordlicht")
  let picture = try #require(NSBitmapImageRep(data: page.picture))
  let corner = try #require(picture.colorAt(x: 3800, y: 40))
  #expect(corner.redComponent > 0.98 && corner.blueComponent > 0.98)
  let isGreen = stride(from: 260, to: 480, by: 4).contains { x in
    guard let color = picture.colorAt(x: x, y: 300) else { return false }
    return color.greenComponent > color.redComponent + 0.25
  }
  #expect(isGreen)
  #expect(page.words.map(\.text).contains("Nordlicht Energie · 2027"))
  #expect(wardrobe.stage.addonErrors.isEmpty)
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aDesignBringsItsOwnFont() async throws {
  let wardrobe = try Wardrobe()
  defer { wardrobe.close() }
  let narrow = URL(filePath: "/System/Library/Fonts/Supplemental/Impact.ttf")
  try wardrobe.install(font: Data(contentsOf: narrow))
  let title = try await wardrobe.page("acme").words.first
  #expect(wardrobe.stage.addonErrors.isEmpty)
  try wardrobe.install(font: nil)
  let usual = try await wardrobe.page("acme").words.first
  #expect(try #require(title).width < #require(usual).width)
  try wardrobe.install(font: Data("no font".utf8))
  let error = await #expect(throws: (any Error).self) { try await wardrobe.page("acme") }
  #expect("\(error?.localizedDescription ?? "")".contains("Bold.ttf"))
}
