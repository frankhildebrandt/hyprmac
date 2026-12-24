import AppKit
import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]

/// Renders the built stage in WebKit without a window. Run through scripts/check-avatar-stage.sh.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theBundledStageDrawsTheFigureInFrontOfTheBackdrop() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  let day = try StageState(light: "day", camera: .full, lights: lights)
  stage.show(day)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  #expect(stage.phase == .ready)

  func colors(_ state: StageState) async throws -> (corner: NSColor, jacket: NSColor) {
    let data = try await stage.still([(state, seconds: 0)], at: 9, width: 320, height: 400)
    let picture = try #require(NSBitmapImageRep(data: data))
    #expect(picture.pixelsWide == 320 && picture.pixelsHigh == 400)
    return (
      try #require(picture.colorAt(x: 4, y: 4)), try #require(picture.colorAt(x: 178, y: 200))
    )
  }
  let bright = try await colors(day)
  #expect(bright.corner.brightnessComponent > 0.98)
  #expect(bright.jacket.brightnessComponent < 0.8)

  var night = day
  try night.apply(["avatar.light", "night"], lights: lights)
  #expect(try await colors(night).corner.brightnessComponent < 0.2)
}

/// WebKit can reload the page at any time, also from its context menu.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theSceneReturnsAfterThePageWasReloaded() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  stage.show(try StageState(light: "night", camera: .full, lights: LightTable()))
  func ready() async throws {
    while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  }
  try await ready()
  stage.view.reload()
  while stage.phase == .ready { try await Task.sleep(for: .milliseconds(5)) }
  try await ready()
  #expect(stage.phase == .ready)
  let isDrawing = try await stage.view.callAsyncJavaScript(
    "return avatar.running", contentWorld: .page)
  #expect(isDrawing as? Bool == true)
  try await Task.sleep(for: .seconds(2.6))
  let picture = try #require(NSBitmapImageRep(data: try await stage.picture()))
  #expect(try #require(picture.colorAt(x: 4, y: 4)).brightnessComponent < 0.2)
}

/// The page goes on drawing the old scene, so nobody would notice.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aSceneThatCannotBeShownIsReportedUntilTheNextOne() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  var reasons: [String] = []
  stage.failed = { reasons.append($0) }
  let day = try StageState(light: "day", camera: .full, lights: LightTable())
  try await start(stage, day)
  #expect(stage.problem == nil)
  try await stage.run(
    "globalThis.show = avatar.show; avatar.show = (_, scene) => show(null, scene)")
  stage.show(day)
  #expect(await eventually { stage.problem != nil })
  #expect(reasons == [stage.problem] && stage.phase == .ready)
  try await stage.run("avatar.show = show")
  stage.show(day)
  #expect(await eventually { stage.problem == nil })
  try await Task.sleep(for: .milliseconds(200))
  #expect(stage.problem == nil && reasons.count == 1)
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aLateFailureOfAnEarlierSceneIsNoProblemOfTheNextOne() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  var reasons: [String] = []
  stage.failed = { reasons.append($0) }
  let day = try StageState(light: "day", camera: .full, lights: LightTable())
  try await start(stage, day)
  try await stage.run(
    """
    globalThis.show = avatar.show
    avatar.show = (_, scene) => {
      avatar.show = show
      setTimeout(() => { show(null, scene); globalThis.isLate = true }, 200)
    }
    """)
  stage.show(day)
  try await Task.sleep(for: .milliseconds(50))
  stage.show(day)
  try await Task.sleep(for: .milliseconds(500))
  #expect(try await stage.run("return globalThis.isLate") as? Bool == true)
  #expect(stage.problem == nil && reasons.isEmpty)
}

/// The page tries the next picture anyway, so one report for each scene is enough.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aPictureThatCannotBeDrawnIsReportedOnce() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  var reasons: [String] = []
  stage.failed = { reasons.append($0) }
  try await start(stage, StageState(light: "day", camera: .full, lights: LightTable()))
  try await stage.run(
    """
    globalThis.requestAnimationFrame = next => setTimeout(next, 10)
    performance.now = () => { throw new Error('No clock') }
    avatar.start()
    """)
  #expect(await eventually { stage.problem == "No clock" })
  try await Task.sleep(for: .milliseconds(200))
  #expect(reasons == ["No clock"] && stage.phase == .ready)
}

@MainActor private func start(_ stage: StageView, _ state: StageState) async throws {
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
}

extension StageView {
  @discardableResult fileprivate func run(_ script: String) async throws -> Any? {
    try await view.callAsyncJavaScript(script, contentWorld: .page)
  }
}

/// A usual change of the light takes its time. After a cut the page goes on drawing and still follows the next state.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aCutOnTheLiveStageIsReadyInItsFirstPicture() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  var state = try StageState(light: "day", camera: .full, lights: lights)
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  func brightness() async throws -> CGFloat {
    let picture = try #require(NSBitmapImageRep(data: try await stage.picture()))
    return try #require(picture.colorAt(x: 4, y: 4)).brightnessComponent
  }
  try await Task.sleep(for: .seconds(2.6))
  #expect(try await brightness() > 0.9)
  try state.apply(["avatar.light", "night"], lights: lights)
  state.cutHere()
  stage.show(state)
  try await Task.sleep(for: .milliseconds(50))
  #expect(try await brightness() < 0.2)
  try state.apply(["avatar.light", "day"], lights: lights)
  stage.show(state)
  try await Task.sleep(for: .milliseconds(50))
  #expect(try await brightness() < 0.9)
  try await Task.sleep(for: .seconds(3))
  #expect(try await brightness() > 0.9)
}

/// The photo fills the picture after the grid has passed, and it follows the light.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aPhotoAppearsBehindTheGridAndDimsWithTheLight() async throws {
  let pictures = FileManager.default.temporaryDirectory.appending(
    path: "pictures-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: pictures) }
  try save(redAndBlue(), to: pictures.appending(path: "photos/a.png"))
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: pictures)
  let empty = try StageState(light: "day", camera: .full, lights: LightTable())
  stage.show(empty)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  var bay = empty
  bay.photo = Photo(source: "/photos/a.png")

  func corners(_ state: StageState, at seconds: Double) async throws -> [NSColor] {
    let data = try await stage.still(
      [(empty, seconds: 0), (state, seconds: 10)], at: seconds, width: 320, height: 200)
    let picture = try #require(NSBitmapImageRep(data: data))
    return try [4, 315].map { try #require(picture.colorAt(x: $0, y: 4)) }
  }
  let shown = try await corners(bay, at: 20)
  #expect(shown[0].redComponent > 0.9 && shown[0].blueComponent < 0.1)
  #expect(shown[1].blueComponent > 0.9 && shown[1].redComponent < 0.1)
  let sweep = try await corners(bay, at: 10 + 2.4 * 0.55)
  #expect(sweep[0].redComponent < 0.5)
  try bay.apply(["avatar.light", "night"], lights: LightTable())
  let night = try await corners(bay, at: 20)
  #expect(night[0].redComponent < 0.7 && night[0].redComponent > night[0].blueComponent)
}

/// The grid keeps standing after the change. Its panels are dark blue and its lines are bright.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theEmptyHolodeckKeepsItsGrid() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let state = try StageState(light: "holodeck", camera: .full, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  let data = try await stage.still([(state, seconds: 0)], at: 30, width: 480, height: 320)
  let picture = try #require(NSBitmapImageRep(data: data))
  let row = try (0..<100).map { try #require(picture.colorAt(x: $0, y: 40)).blueComponent }
  #expect(try #require(row.min()) < 0.35)
  #expect(try #require(row.max()) - (try #require(row.min())) > 0.1)
}

/// The holodeck is never built up. It stands behind the tiles into which the last colour breaks.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theHolodeckStandsBehindWhatFalls() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  var day = try StageState(light: "day", camera: .full, lights: lights)
  stage.show(day)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  let white = day
  try day.apply(["avatar.light", "holodeck"], lights: lights)
  /// The share of light points in a part of the wall beside the figure.
  func bright(at seconds: Double) async throws -> Double {
    let data = try await stage.still(
      [(white, seconds: 0), (day, seconds: 10)], at: seconds, width: 480, height: 320)
    let picture = try #require(NSBitmapImageRep(data: data))
    let points = stride(from: 0, to: 140, by: 4).flatMap { x in
      stride(from: 0, to: 160, by: 4).map { (x, $0) }
    }
    let light = try points.count { try #require(picture.colorAt(x: $0, y: $1)).redComponent > 0.8 }
    return Double(light) / Double(points.count)
  }
  #expect(try await bright(at: 10.02) > 0.95)
  let half = try await bright(at: 10.55)
  #expect(half > 0.2 && half < 0.9)
  #expect(try await bright(at: 11.6) < 0.05)
}

/// Every effect changes the picture and is gone afterwards. The beam touches only the figure itself.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func anEffectPlaysOnceAndLeavesThePictureAsItWas() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let lights = LightTable()
  let empty = try StageState(light: "day", camera: .full, lights: lights)
  stage.show(empty)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  /// How many points of the backdrop beside the figure are not white.
  func tinted(_ state: StageState, at seconds: Double) async throws -> Int {
    let data = try await stage.still(
      [(empty, seconds: 0), (state, seconds: 10)], at: seconds, width: 320, height: 200)
    let picture = try #require(NSBitmapImageRep(data: data))
    return try (0..<100).count { x in
      let color = try #require(picture.colorAt(x: x, y: 40))
      return min(color.redComponent, color.greenComponent, color.blueComponent) < 0.9
    }
  }
  for effect in Effect.allCases where effect != .beam {
    var state = empty
    try state.apply(["avatar.effect", effect.rawValue], lights: lights)
    #expect(try await tinted(state, at: 11.4) > 0, "\(effect)")
    #expect(try await tinted(state, at: 27) == 0, "\(effect)")
  }
}

/// The slide keeps its own colours. Red is left of the middle of the display, blue is right of it.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theDisplayShowsTheSlideInItsOwnColours() async throws {
  let pictures = FileManager.default.temporaryDirectory.appending(
    path: "pictures-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: pictures) }
  try save(redAndBlue(), to: pictures.appending(path: "slides/a.png"))
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: pictures)
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  state.show(Display(source: "/slides/a.png", side: .right))
  let data = try await stage.still([(state, seconds: 0)], at: 12, width: 960, height: 540)
  let picture = try #require(NSBitmapImageRep(data: data))
  let row = try (0..<960).map { try #require(picture.colorAt(x: $0, y: 230)) }
  let red = row.indices.filter { row[$0].redComponent > 0.97 && row[$0].blueComponent < 0.03 }
  let blue = row.indices.filter { row[$0].blueComponent > 0.97 && row[$0].redComponent < 0.03 }
  #expect(red.count > 150 && blue.count > 150)
  #expect(try #require(red.max()) < (try #require(blue.min())))
  #expect(try #require(blue.max()) < 950)
}

/// The clock decides which frame is visible, also when it jumps back.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theDisplayPlaysAMovieByTheClock() async throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: "movie-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let movie = folder.appending(path: "clip.mp4")
  try redThenBlue.write(to: movie)
  let source = try PictureStore(folder, .slides).take(movie.path)
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: folder)
  let empty = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(empty)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  /// The redness of the middle of the display.
  func red(at seconds: Double, from start: Double, loop: Bool = false) async throws -> CGFloat {
    var state = empty
    state.show(
      try DisplayPatch(#"{"loop":\#(loop)}"#).applied(
        to: Display(source: source, side: .right), sources: [], side: .right))
    let data = try await stage.still(
      [(empty, seconds: start - 5), (state, seconds: start)], at: start + seconds,
      width: 640, height: 360)
    let picture = try #require(NSBitmapImageRep(data: data))
    let color = try #require(picture.colorAt(x: 430, y: 150))
    return color.redComponent - color.blueComponent
  }
  #expect(try await red(at: 0.95, from: 10) > 0.5)
  #expect(try await red(at: 1.5, from: 30) < -0.5)
  #expect(try await red(at: 9, from: 50) < -0.5)
  #expect(try await red(at: 8.9, from: 70, loop: true) > 0.5)
}

/// macOS stops the drawing loop of a covered window. An agent still wants to see its slide,
/// here a movie that has turned blue in the meantime. The camera has found the new place, too.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aPictureOfACoveredStageShowsTheCurrentSlide() async throws {
  let pictures = FileManager.default.temporaryDirectory.appending(
    path: "pictures-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: pictures) }
  try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
  try redThenBlue.write(to: pictures.appending(path: "clip.mp4"))
  let source = try PictureStore(pictures, .slides).take(pictures.appending(path: "clip.mp4").path)
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: pictures)
  stage.view.frame.size = CGSize(width: 960, height: 540)
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  _ = try await stage.view.callAsyncJavaScript(
    "globalThis.requestAnimationFrame = () => 0", contentWorld: .page)
  state.show(
    try DisplayPatch(#"{"card":{"title":"a"}}"#).applied(to: nil, sources: [], side: .left))
  stage.show(state)
  try await Task.sleep(for: .seconds(1))
  state.show(nil)
  stage.show(state)
  state.show(
    try DisplayPatch(#"{"file":"/a.mp4","size":"large"}"#).applied(
      to: nil, sources: [source], side: .right))
  stage.show(state)
  try await Task.sleep(for: .seconds(3))
  let picture = try #require(NSBitmapImageRep(data: try await stage.picture()))
  let y = picture.pixelsHigh * 230 / 540
  let blue = try (0..<picture.pixelsWide).filter { x in
    let color = try #require(picture.colorAt(x: x, y: y))
    return color.blueComponent > 0.9 && color.redComponent < 0.1
  }
  #expect(blue.count > 150)
  #expect(try #require(blue.last) < picture.pixelsWide - 10)
}

/// Bars in green grow on a card that needs no picture. They reach further up for a higher value.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aCardDrawsItsValuesAndMovesToNewOnes() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let start = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(start)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  func state(_ value: Int) throws -> StageState {
    var state = start
    state.show(
      try DisplayPatch(
        ##"{"card":{"accent":"#00ff00","chart":{"kind":"bars","values":[{"label":"a","value":\##(value)},{"label":"b","value":10}]}}}"##
      ).applied(to: nil, sources: [], side: .right))
    return state
  }
  var green: [Int] = []
  for (index, states) in try [[state(2)], [state(2), state(9)]].enumerated() {
    let timed = states.enumerated().map { ($1, seconds: Double(index * 100 + $0 * 20)) }
    let data = try await stage.still(timed, at: Double(index * 100 + 50), width: 960, height: 540)
    let picture = try #require(NSBitmapImageRep(data: data))
    var count = 0
    for x in stride(from: 0, to: 960, by: 4) {
      for y in stride(from: 0, to: 540, by: 4) {
        let colour = try #require(picture.colorAt(x: x, y: y))
        if colour.greenComponent > 0.5 && colour.redComponent < 0.2 && colour.blueComponent < 0.3 {
          count += 1
        }
      }
    }
    green.append(count)
  }
  #expect(green[0] > 100 && green[1] > green[0] * 5 / 4, "\(green)")
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aMovieBehindTheSceneStartsAgainAtItsEnd() async throws {
  let folder = FileManager.default.temporaryDirectory.appending(path: "movie-" + UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: folder) }
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let movie = folder.appending(path: "clip.mp4")
  try redThenBlue.write(to: movie)
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: folder)
  var state = try StageState(light: "day", camera: .full, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  state.photo = try PhotoPatch(#"{"duration":0}"#).applied(
    to: nil, source: PictureStore(folder, .photos).take(movie.path))
  for (seconds, isRed) in [(0.5, true), (1.5, false), (2.5, true)] {
    let data = try await stage.still(
      [(state, seconds: 10)], at: 10 + seconds, width: 320, height: 240)
    let color = try #require(NSBitmapImageRep(data: data)?.colorAt(x: 20, y: 20))
    #expect((color.redComponent > color.blueComponent) == isRed, "after \(seconds) s")
  }
}

/// WebKit needs three times longer to write a canvas into an existing sRGB texture than to replace it.
/// Cards, notices and movies change in every frame, so they must take the fast way.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func movingPicturesTakeTheFastWayToTheGraphicsCard() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  var state = try StageState(light: "holodeck", camera: .auto, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  _ = try await stage.view.callAsyncJavaScript(
    """
    const gl = document.querySelector('canvas').getContext('webgl2')
    globalThis.ways = { texImage2D: 0, texSubImage2D: 0 }
    for (const name of Object.keys(ways)) {
      const original = gl[name].bind(gl)
      gl[name] = (...values) => {
        if (values.at(-1) instanceof HTMLCanvasElement) ways[name]++
        return original(...values)
      }
    }
    """, contentWorld: .page)
  state.show(
    try DisplayPatch(#"{"card":{"number":{"value":7}}}"#)
      .applied(to: nil, sources: [], side: .right))
  _ = try state.notify(NoticePatch(#"{"title":"Tea"}"#))
  state.speech = Speech("Hello there", after: nil)
  for seconds in [10.2, 10.6, 11.0] {
    _ = try await stage.still([(state, seconds: 10)], at: seconds, width: 320, height: 240)
  }
  let ways = try await stage.view.callAsyncJavaScript("return ways", contentWorld: .page)
  let counts = try #require(ways as? [String: Int])
  #expect(counts["texSubImage2D"] == 0 && counts["texImage2D", default: 0] > 4, "\(counts)")
}

/// The camera steps back for a large display. The orange outline stays as thick as on a normal one.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theOutlineIsAsThickOnALargeDisplay() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  let start = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(start)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  /// The height of the upper and the lower orange line where both displays have their outline.
  func thickness(_ size: String, at seconds: Double) async throws -> Int {
    var state = start
    state.show(
      try DisplayPatch(#"{"size":"\#(size)","focus":2,"card":{"items":["a","b","c"]}}"#)
        .applied(to: nil, sources: [], side: .right))
    let data = try await stage.still(
      [(state, seconds: seconds)], at: seconds + 20, width: 2560, height: 1440)
    let picture = try #require(NSBitmapImageRep(data: data))
    return try (300..<700).count { y in
      let colour = try #require(picture.colorAt(x: 1030, y: y))
      return colour.redComponent > 0.7 && colour.greenComponent < 0.75
        && colour.blueComponent < 0.3
    }
  }
  let normal = try await thickness("normal", at: 0)
  let large = try await thickness("large", at: 100)
  #expect(normal > 6 && abs(normal - large) <= 1, "\(normal) \(large)")
}

/// A bright lens remains visible between the cinema screen and two lines of captions.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aCinemaProjectorClearsTheSubtitles() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  try await stage.prepareForFilm()
  let empty = try StageState(light: "night", camera: .auto, lights: LightTable())
  var talk = empty
  talk.show(
    try DisplayPatch(#"{"size":"cinema","card":{"title":"Test"}}"#)
      .applied(to: nil, sources: [], side: .right))
  talk.speech = Speech("The beam of light comes from the lens of the projector.", after: nil)
  let data = try await stage.still(
    [(empty, seconds: 0), (talk, seconds: 6)], at: 8.5, width: 960, height: 540)
  let image = try #require(NSBitmapImageRep(data: data))

  func cyan(_ x: Int, _ y: Int) throws -> Bool {
    let pixel = try #require(image.colorAt(x: x, y: y))
    return pixel.redComponent < 0.6 && pixel.greenComponent > 0.82 && pixel.blueComponent > 0.9
  }

  /// The thin edge of the glass does not light two full rows.
  let columns = try (470..<585).count { x in
    try (340..<444).contains { y in try cyan(x, y) && cyan(x, y + 1) }
  }
  #expect(columns >= 5, "Visible lens width in pixels: \(columns)")
}

/// Sample the slide colours, excluding the moving figure and the light around the glass.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func projectionShapesDifferOnlyDuringTheirEntranceAndExit() async throws {
  let pictures = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: pictures) }
  try save(redAndBlue(), to: pictures.appending(path: "slides/a.png"))
  let empty = try StageState(light: "day", camera: .auto, lights: LightTable())
  var openings = Set<[Int]>()
  var middles = Set<[Int]>()
  var endings = Set<[Int]>()
  for style in Display.Projection.allCases {
    let stage = StageView(files: URL(filePath: try #require(files)), pictures: pictures)
    stage.show(empty)
    while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
    _ = try await stage.view.callAsyncJavaScript("avatar.running = false", contentWorld: .page)
    var state = empty
    var slide = Display(source: "/slides/a.png", side: .right)
    slide.projection = style
    state.show(slide)
    func sample(_ seconds: Double, closing: Bool = false) async throws -> [Int] {
      let states = closing ? [(empty, 14.0)] : seconds < 11 ? [(empty, 0.0), (state, 10.0)] : []
      let data = try await stage.still(states, at: seconds, width: 640, height: 360)
      let image = try #require(NSBitmapImageRep(data: data))
      return try stride(from: 40, to: 320, by: 6).flatMap { y in
        try stride(from: 280, to: 630, by: 6).map { x in
          let pixel = try #require(image.colorAt(x: x, y: y))
          return Int((pixel.redComponent - pixel.blueComponent) * 2)
        }
      }
    }
    openings.insert(try await sample(10.8))
    middles.insert(try await sample(13))
    endings.insert(try await sample(14.55, closing: true))
  }
  #expect(openings.count == 4)
  #expect(middles.count == 1)
  #expect(endings.count == 4)
}

/// Sample red pixels on either side of the instant when the scan finishes.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theLastScanRowsFadeBeforeTheGlassSettles() async throws {
  let pictures = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: pictures) }
  try save(redAndBlue(), to: pictures.appending(path: "slides/a.png"))
  let stage = StageView(files: URL(filePath: try #require(files)), pictures: pictures)
  var state = try StageState(light: "day", camera: .auto, lights: LightTable())
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  _ = try await stage.view.callAsyncJavaScript("avatar.running = false", contentWorld: .page)
  var slide = Display(source: "/slides/a.png", side: .right)
  slide.projection = .scan
  state.show(slide)
  let early = try await stage.still([(state, 10)], at: 11.279, width: 640, height: 360)
  let late = try await stage.still([], at: 11.28, width: 640, height: 360)
  let before = try #require(NSBitmapImageRep(data: early))
  let after = try #require(NSBitmapImageRep(data: late))
  var changes: [CGFloat] = []
  for x in stride(from: 280, to: 480, by: 10) {
    for y in 0..<360 {
      let pixel = try #require(after.colorAt(x: x, y: y))
      if pixel.redComponent > 0.99 && pixel.blueComponent < 0.01 {
        changes.append(try #require(before.colorAt(x: x, y: y)).blueComponent)
      }
    }
  }
  #expect(changes.count > 80)
  #expect(try #require(changes.max()) < 0.02)
}

/// The lips follow the microphone while the page draws on its own, without a new state for every sound.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aHeardVowelOpensTheMouthAndSilenceClosesIt() async throws {
  let stage = StageView(files: URL(filePath: try #require(files)))
  var state = try StageState(light: "day", camera: .close, lights: LightTable())
  state.microphone = true
  stage.show(state)
  while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
  /// Points as dark as the inside of the mouth in the middle of the face.
  func opening(_ visemes: [String: Double]) async throws -> Int {
    stage.hear(visemes)
    try await Task.sleep(for: .milliseconds(300))
    let picture = try #require(NSBitmapImageRep(data: try await stage.picture()))
    let points = stride(from: 0.35, to: 0.65, by: 0.01).flatMap { x in
      stride(from: 0.6, to: 1, by: 0.01).map { (x, $0) }
    }
    return try points.count { x, y in
      let place = (Int(x * Double(picture.pixelsWide)), Int(y * Double(picture.pixelsHigh)))
      let colour = try #require(picture.colorAt(x: place.0, y: place.1))
      return colour.redComponent < 0.45 && colour.redComponent > 2 * colour.greenComponent
    }
  }
  let closed = try await opening([:])
  let wide = try await opening(["aa": 1])
  let round = try await opening(["U": 1])
  let again = try await opening([:])
  #expect(
    wide > 2 * round && round > closed && again < round, "\(closed) \(wide) \(round) \(again)")
}
