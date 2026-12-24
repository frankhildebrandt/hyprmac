import AVFoundation
import AppKit
import HyprAvatarControl
import HyprIPC
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// Makes real films in WebKit without a window. Run through scripts/check-avatar-stage.sh.
@MainActor private final class Location {
  let folder = FileManager.default.temporaryDirectory.appending(path: "film-" + UUID().uuidString)
  var file: URL { folder.appending(path: "film.mp4") }
  private var addons: URL { folder.appending(path: "addons") }
  private(set) var progress: [Double] = []

  init() throws {
    try FileManager.default.createDirectory(
      at: folder.appending(path: "slides"), withIntermediateDirectories: true)
    for (name, color) in [("red", NSColor.red), ("blue", NSColor.blue)] {
      try plain(color).write(to: folder.appending(path: "slides/\(name).png"))
    }
  }

  /// A prop with this module lies in the folder of the installed add-ons.
  func install(_ id: String, module: String) throws {
    let prop = addons.appending(path: id)
    try FileManager.default.createDirectory(at: prop, withIntermediateDirectories: true)
    let manifest =
      #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"prop","main":"main.js","prompt":"A \#(id)"}"#
    try manifest.write(to: prop.appending(path: "addon.json"), atomically: true, encoding: .utf8)
    try module.write(to: prop.appending(path: "main.js"), atomically: true, encoding: .utf8)
  }

  /// A design with this text as its logo.
  func install(logo: String) throws {
    let design = addons.appending(path: "acme")
    try FileManager.default.createDirectory(at: design, withIntermediateDirectories: true)
    let manifest =
      ##"{"format":1,"id":"acme","name":"Acme","kind":"design","prompt":"Acme","design":{"colors":["#e30613"],"logo":"logo.png"}}"##
    try manifest.write(to: design.appending(path: "addon.json"), atomically: true, encoding: .utf8)
    try logo.write(to: design.appending(path: "logo.png"), atomically: true, encoding: .utf8)
  }

  /// The commands prepare the stage before the talk.
  func shoot(
    _ deck: String, _ format: FilmFormat, on commands: [[String]] = [], isSilent: Bool = false
  ) async throws -> FilmReader {
    let voice = VoiceDesk(
      send: { _ in
        (try JSONEncoder().encode(["audioContent": hum.wav.base64EncodedString()]), 200)
      }, listen: { _, _ in [] })
    voice.use(try Voice("de-DE-Chirp3-HD-Kore"))
    if !isSilent { voice.unlock([.cloud: "secret"]) }
    let lights = LightTable()
    var store = AddonStore(addons)
    _ = try store.load()
    var stage = try StageState(light: "holodeck", camera: .auto, lights: lights)
    for args in commands { try stage.apply(args, lights: lights, addons: store.addons) }
    let talk = FilmTalk(
      deck: try DeckPlan(deck).deck(pages: [], side: .right) { $0 }.film(), stage: stage,
      voice: voice, lights: lights, addons: store.addons)
    try await talk.waitForVoice()
    let studio = FilmStudio(
      files: URL(filePath: try #require(files)), addons: addons, pictures: folder)
    try await studio.shoot(talk, format, file) { progress.append($0) }
    return try await FilmReader(file)
  }

  func stage() throws -> StageView {
    StageView(files: URL(filePath: try #require(files)), addons: addons, pictures: folder)
  }

  func close() { try? FileManager.default.removeItem(at: folder) }
}

/// One second of a low tone.
private let hum = Recording(
  samples: (0..<24000).reduce(into: Data()) { data, index in
    let level = Int16(12000 * sin(Double(index) * 2 * .pi * 220 / 24000 + .pi / 2))
    withUnsafeBytes(of: level.littleEndian) { data.append(contentsOf: $0) }
  }, rate: 24000)

private func plain(_ color: NSColor) throws -> Data {
  let picture = try #require(
    NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 160, pixelsHigh: 90, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
  color.set()
  NSRect(x: 0, y: 0, width: 160, height: 90).fill()
  return try #require(picture.representation(using: .png, properties: [:]))
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aFilmHasItsShapeItsSlidesAndItsSoundAtTheRightTime() async throws {
  let set = try Location()
  defer { set.close() }
  let film = try await set.shoot(
    #"{"transition":"cut","slides":[{"file":"/slides/red.png","seconds":3},{"file":"/slides/blue.png","say":"Guten Tag."}]}"#,
    FilmFormat(width: 640, height: 360, fps: 25))

  #expect(film.size == CGSize(width: 640, height: 360) && abs(film.seconds - 5.2) < 0.05)
  let times = try film.times()
  #expect(times.count == 130)
  #expect(zip(times, times.dropFirst()).allSatisfy { abs($1 - $0 - 0.04) < 1e-6 })
  #expect(set.progress == set.progress.sorted() && set.progress.last == 1)

  let (first, second) = (try await film.picture(at: 2.9), try await film.picture(at: 3.5))
  let before = try #require(first.colorAt(x: 450, y: 170))
  let after = try #require(second.colorAt(x: 450, y: 170))
  #expect(before.redComponent > 0.8 && before.blueComponent < 0.2, "\(before)")
  #expect(after.blueComponent > 0.8 && after.redComponent < 0.2, "\(after)")
  #expect(abs(try #require(try film.soundBegins()) - 3) < 0.03)
  let speaking = try await film.picture(at: 3.4)
  #expect(subtitle(first) < 10)
  #expect(subtitle(speaking) > 60)
}

/// The second slide begins between the last picture of one second and the first one of the next.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aSlideBetweenTwoPortionsOfTheFilmIsNotLost() async throws {
  let set = try Location()
  defer { set.close() }
  let film = try await set.shoot(
    #"{"transition":"cut","slides":[{"file":"/slides/red.png","seconds":2.95},{"file":"/slides/blue.png","seconds":2,"commands":[["avatar.camera","wide"]]}]}"#,
    FilmFormat(width: 640, height: 360, fps: 12), isSilent: true)
  let color = try #require(try await film.picture(at: 4.5).colorAt(x: 420, y: 160))
  #expect(color.blueComponent > 0.8 && color.redComponent < 0.2, "\(color)")
}

/// The prop of the first slide leaves, another one walks in with the figure, and nobody sees how.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aCutShowsTheWholeNextSceneAtOnce() async throws {
  let set = try Location()
  defer { set.close() }
  for (id, color) in [("pink", "0xff00ff"), ("lime", "0x00ff00")] {
    try set.install(
      id,
      module: """
        export default ({ THREE }) => {
          const root = new THREE.Group()
          root.add(new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: \(color) })))
          root.children[0].position.y = 0.5
          return { root }
        }
        """)
  }
  let film = try await set.shoot(
    #"{"slides":[{"cut":true,"seconds":1,"commands":[["avatar.prop.set",{"id":"pink"}]]},{"cut":true,"seconds":1,"commands":[["avatar.prop.remove","pink"],["avatar.prop.set",{"id":"lime"}],["avatar.move",-1,0]]}]}"#,
    FilmFormat(width: 480, height: 320, fps: 12), isSilent: true)
  #expect(film.seconds == 2)
  func colors(at time: Double) async throws -> (pink: Int, lime: Int) {
    let picture = try await film.picture(at: time)
    return (
      picture.count { $0 > 0.7 && $1 < 0.5 && $2 > 0.7 },
      picture.count { $0 < 0.7 && $1 > 0.7 && $2 < 0.5 }
    )
  }
  let (first, before, after, last) = (
    try await colors(at: 0.01), try await colors(at: 0.95), try await colors(at: 1.01),
    try await colors(at: 1.95)
  )
  #expect(first.pink > 300 && before.pink > 300 && before.lime == 0)
  #expect(
    after.pink == 0 && after.lime > 300 && abs(after.lime - last.lime) < after.lime / 20,
    "\(after) \(last)")
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aFilmWithoutAVoiceHasASilentTrack() async throws {
  let set = try Location()
  defer { set.close() }
  let film = try await set.shoot(
    #"{"slides":[{"card":{"title":"a"},"say":"Guten Tag.","seconds":2}]}"#,
    FilmFormat(width: 240, height: 320, fps: 12), isSilent: true)
  #expect(film.size == CGSize(width: 240, height: 320) && film.seconds >= 2)
  #expect(try film.soundBegins() == nil)
}

/// The prop takes its time, but the film waits for it.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func everyAddonIsThereInTheFirstPicture() async throws {
  let set = try Location()
  defer { set.close() }
  try set.install(
    "crate",
    module: """
      export default async ({ THREE }) => {
        await new Promise((done) => setTimeout(done, 700))
        const root = new THREE.Group()
        root.add(new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshBasicMaterial({ color: 0xff00ff })))
        root.children[0].position.y = 0.5
        return { root }
      }
      """)
  let film = try await set.shoot(
    #"{"slides":[{"card":{"title":"a"},"seconds":1}]}"#,
    FilmFormat(width: 480, height: 320, fps: 12), on: [["avatar.prop.set", #"{"id":"crate"}"#]])
  let magenta = try await film.picture(at: 0).count { $0 > 0.7 && $1 < 0.5 && $2 > 0.7 }
  #expect(magenta > 300)
}

/// An add-on that never finishes must not hold up whoever cancels. WebKit ends its call only when it cleans up the
/// page, and for a page with that many objects this takes minutes.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func anAddonThatNeverFinishesDoesNotHoldUpWhoeverCancels() async throws {
  let set = try Location()
  defer { set.close() }
  try set.install(
    "sloth",
    module: """
      const hoard = Array.from({ length: 2e6 }, () => ({}))
      export default () => new Promise(() => { globalThis.sleeps = hoard.length > 0 })
      """)
  let stage = try set.stage()
  try await stage.prepareForFilm()
  let stuck = Task { try await stage.measure(["/addons/sloth/1/main.js"]) }
  while try await stage.film("return globalThis.sleeps") as? Bool != true {
    try await Task.sleep(for: .milliseconds(20))
  }
  stuck.cancel()
  let start = ContinuousClock.now
  await #expect(throws: CancellationError.self) { try await stuck.value }
  #expect(ContinuousClock.now - start < .seconds(5))
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aCancelledFilmLeavesNoFile() async throws {
  let set = try Location()
  defer { set.close() }
  let running = Task {
    try await set.shoot(
      #"{"slides":[{"card":{"title":"a"},"seconds":60}]}"#,
      FilmFormat(width: 480, height: 320, fps: 12))
  }
  #expect(await eventually { !set.progress.isEmpty })
  #expect(FileManager.default.fileExists(atPath: set.file.path))
  running.cancel()
  await #expect(throws: CancellationError.self) { try await running.value }
  #expect(!FileManager.default.fileExists(atPath: set.file.path))
}

/// How many points beside the feet of the figure are as bright as the words of a subtitle. A light in
/// the room may pass for a few of them, because the video chip does not compress every film alike.
@MainActor private func subtitle(_ picture: NSBitmapImageRep) -> Int {
  picture.count(left: 0.5, top: 0.8) { min($0, $1, $2) > 0.7 }
}

extension NSBitmapImageRep {
  /// Count the points whose red, green and blue fulfil a condition, right of and below these parts of the picture.
  fileprivate func count(
    left: Double = 0, top: Double = 0, where fits: (CGFloat, CGFloat, CGFloat) -> Bool
  ) -> Int {
    let columns = Int(Double(pixelsWide) * left)..<pixelsWide
    return (Int(Double(pixelsHigh) * top)..<pixelsHigh).reduce(0) { sum, y in
      sum
        + columns.count { x in
          guard let color = colorAt(x: x, y: y) else { return false }
          return fits(color.redComponent, color.greenComponent, color.blueComponent)
        }
    }
  }
}

/// At the same instant the rising rows cover the lower part of the slide at both frame rates.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aScanBeginsAtTheBottomAtBothFilmRates() async throws {
  for fps in [12, 30] {
    let set = try Location()
    defer { set.close() }
    let film = try await set.shoot(
      #"{"projection":"scan","slides":[{"file":"/slides/red.png","seconds":1.8}]}"#,
      FilmFormat(width: 640, height: 360, fps: fps))
    let midway = try await film.picture(at: 5.0 / 6)
    let open = try await film.picture(at: 1.7)
    func red(_ image: NSBitmapImageRep, _ y: Int) throws -> Bool {
      let color = try #require(image.colorAt(x: 450, y: y))
      return color.redComponent > 0.8 && color.blueComponent < 0.2
    }
    #expect(try !red(midway, 90))
    #expect(try red(midway, 210))
    #expect(try red(open, 90))
    #expect(try red(open, 210))
  }
}

/// At 12 fps the cue falls between the last picture in the first batch and the next batch.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aProjectionBetweenFilmBatchesReachesTheNextPicture() async throws {
  let set = try Location()
  defer { set.close() }
  let film = try await set.shoot(
    #"{"slides":[{"file":"/slides/red.png","seconds":0.99},{"file":"/slides/blue.png","side":"left","projection":"scan","seconds":3.5}]}"#,
    FilmFormat(width: 640, height: 360, fps: 12))
  let slide = try await film.picture(at: 4)
  let blue = try #require(slide.colorAt(x: 190, y: 170))
  #expect(blue.blueComponent > 0.8 && blue.redComponent < 0.2, "\(blue)")
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aFilmIsNotMadeWithoutTheLogoOfItsDesign() async throws {
  let set = try Location()
  defer { set.close() }
  try set.install(logo: "no picture")
  let error = await #expect(throws: CommandError.self) {
    try await set.shoot(
      #"{"design":"acme","slides":[{"card":{"title":"a"},"seconds":0.5}]}"#,
      FilmFormat(width: 320, height: 180, fps: 12), isSilent: true)
  }
  #expect(error?.message.contains("logo.png") == true)
  #expect(!FileManager.default.fileExists(atPath: set.file.path))
}
