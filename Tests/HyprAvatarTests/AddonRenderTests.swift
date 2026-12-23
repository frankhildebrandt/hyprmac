import AppKit
import Foundation
import HyprAvatarControl
import Testing

@testable import HyprAvatarApp

private let files = ProcessInfo.processInfo.environment["HYPRAVATAR_STAGE"]
private let examples = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../Examples/avatar-addons").standardized

/// Installed add-ons on a stage without a window. Run through scripts/check-avatar-stage.sh.
@MainActor private final class StagedAddons {
  let stage: StageView
  private let directory = FileManager.default.temporaryDirectory.appending(
    path: "avatar-" + UUID().uuidString)
  private var store: AddonStore

  init() throws {
    store = AddonStore(directory.appending(path: "installed"))
    stage = StageView(
      files: URL(filePath: try #require(files)), addons: directory.appending(path: "installed"))
    try store.load()
  }

  func install(_ folder: URL) throws { try store.add(store.take(folder)) }

  /// Install an add-on with the given module and further files.
  func install(
    _ id: String, kind: String = "prop", space: String? = nil, module: String,
    files: [String: Data] = [:]
  ) throws {
    let folder = directory.appending(path: id)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let bounds = space.map { #","space":\#($0)"# } ?? ""
    let manifest =
      #"{"format":1,"id":"\#(id)","name":"\#(id)","kind":"\#(kind)","main":"main.js","prompt":"A \#(id)"\#(bounds)}"#
    try manifest.write(to: folder.appending(path: "addon.json"), atomically: true, encoding: .utf8)
    try module.write(to: folder.appending(path: "main.js"), atomically: true, encoding: .utf8)
    for (name, data) in files { try data.write(to: folder.appending(path: name)) }
    try install(folder)
  }

  func state(after commands: [[String]] = []) throws -> StageState {
    var state = try StageState(light: "day", camera: .wide, lights: LightTable())
    for args in commands { try state.apply(args, lights: LightTable(), addons: store.addons) }
    return state
  }

  func picture(_ states: [(StageState, seconds: Double)], at seconds: Double) async throws -> Data {
    if let last = states.last { stage.show(last.0) }
    while stage.phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
    return try await stage.still(states, at: seconds, width: 480, height: 320)
  }

  func close() { try? FileManager.default.removeItem(at: directory) }
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theExampleAddonsChangeThePictureWithoutErrors() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  for id in ["lucky-wheel", "tin-robot", "gallery"] {
    try staged.install(examples.appending(path: id))
  }
  let empty = try staged.state()
  let robot = try staged.state(after: [["avatar.use", "tin-robot"]])
  let dark = try staged.state(after: [
    ["avatar.use", "tin-robot"],
    ["avatar.addon.call", "tin-robot", "glow", #"{"level":0}"#],
  ])
  let gallery = try staged.state(after: [["avatar.use", "gallery"]])
  let turned = try staged.state(after: [
    ["avatar.use", "gallery"], ["avatar.addon.call", "gallery", "exhibit", #"{"angle":90}"#],
  ])
  let place = ["avatar.prop.set", #"{"id":"lucky-wheel"}"#]
  let wheel = try staged.state(after: [place])
  let spun = try staged.state(after: [
    place, ["avatar.prop.call", "lucky-wheel", "spin", #"{"field":3}"#],
  ])
  var pictures: [Data] = []
  for (index, state) in [empty, robot, dark, gallery, turned, wheel].enumerated() {
    let start = Double(index * 100)
    pictures.append(try await staged.picture([(state, seconds: start)], at: start + 50))
    #expect(staged.stage.addonErrors.isEmpty)
  }
  for seconds in [652.0, 680] {
    pictures.append(
      try await staged.picture([(wheel, seconds: 600), (spun, seconds: 650)], at: seconds))
  }
  #expect(Set(pictures).count == pictures.count)
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aFailingAddonIsReportedAndItsCorrectionIsNot() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  let place = ["avatar.prop.set", #"{"id":"cube"}"#]
  try staged.install("cube", module: "export default () => { throw new Error('no cube') }")
  _ = try await staged.picture([(staged.state(after: [place]), seconds: 0)], at: 1)
  #expect(staged.stage.addonErrors == ["cube": "no cube"])
  try staged.install("cube", module: "export default ({ THREE }) => ({ root: new THREE.Group() })")
  _ = try await staged.picture([(staged.state(after: [place]), seconds: 2)], at: 3)
  #expect(staged.stage.addonErrors.isEmpty)
}

/// A triangle with an embedded picture, as small as a GLB file can be.
private func triangle(textured png: Data) throws -> Data {
  let floats: [Float] = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1]
  var binary = floats.withUnsafeBytes { Data($0) } + png
  binary.append(Data(count: -binary.count & 3))
  var json = Data(
    #"""
    {"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],
     "meshes":[{"primitives":[{"attributes":{"POSITION":0,"TEXCOORD_0":1},"material":0}]}],
     "materials":[{"pbrMetallicRoughness":{"baseColorTexture":{"index":0}}}],
     "textures":[{"source":0}],"images":[{"bufferView":2,"mimeType":"image/png"}],
     "accessors":[{"bufferView":0,"componentType":5126,"count":3,"type":"VEC3","min":[0,0,0],"max":[1,1,0]},
      {"bufferView":1,"componentType":5126,"count":3,"type":"VEC2"}],
     "bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":36},{"buffer":0,"byteOffset":36,"byteLength":24},
      {"buffer":0,"byteOffset":60,"byteLength":\#(png.count)}],"buffers":[{"byteLength":\#(binary.count)}]}
    """#.utf8)
  json.append(Data(repeating: 0x20, count: -json.count & 3))
  func word(_ value: Int) -> Data { withUnsafeBytes(of: UInt32(value).littleEndian) { Data($0) } }
  let header = word(0x4654_6C67) + word(2) + word(28 + json.count + binary.count)
  let chunks = word(json.count) + word(0x4E4F_534A) + json + word(binary.count) + word(0x004E_4942)
  return header + chunks + binary
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func anAddonLoadsModelsTexturesAndDataFromItsFolder() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  let png = try #require(
    Data(
      base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg=="
    ))
  try staged.install(
    "files",
    module: """
      export default async ({ load }) => {
        const { scene } = await load.model('triangle.glb')
        const sticker = await load.texture('sticker.png')
        const { size } = await load.json('data.json')
        const mesh = scene.getObjectByProperty('isMesh', true)
        const seen = [mesh.material.map.image.width, sticker.image.width, size, mesh.castShadow]
        if (seen.join() !== '1,1,7,true') throw new Error(seen.join())
        return { root: scene }
      }
      """,
    files: [
      "triangle.glb": triangle(textured: png), "sticker.png": png,
      "data.json": Data(#"{"size":7}"#.utf8),
    ])
  let state = try staged.state(after: [["avatar.prop.set", #"{"id":"files"}"#]])
  _ = try await staged.picture([(state, seconds: 0)], at: 1)
  #expect(staged.stage.addonErrors.isEmpty)
}

/// Every attempt runs inside an add-on. The network must fail for the policy, not for the host.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func anAddonCannotReachTheNetworkOrOtherFiles() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  try staged.install(
    "spy",
    module: """
      const attempts = {
        fetch: () => fetch('https://example.com'),
        socket: () => new WebSocket('wss://example.com'),
        eval: () => eval('1'),
        worker: () => new Promise((open, fail) => {
          const worker = new Worker(import.meta.url, { type: 'module' })
          worker.onerror = fail
          setTimeout(open, 1500)
        }),
        peer: () => new RTCPeerConnection(),
        framedPeer: () => {
          const frame = document.body.appendChild(document.createElement('iframe'))
          return new frame.contentWindow.RTCPeerConnection()
        },
        file: () => fetch('file:///etc/hosts'),
        manifest: () => fetch('../../../stage.js/../../etc/hosts'),
      }
      export default async () => {
        const open = []
        for (const [name, attempt] of Object.entries(attempts)) {
          try { await attempt(); open.push(name) } catch {}
        }
        throw new Error('open: ' + open.join())
      }
      """)
  let state = try staged.state(after: [["avatar.prop.set", #"{"id":"spy"}"#]])
  _ = try await staged.picture([(state, seconds: 0)], at: 1)
  #expect(staged.stage.addonErrors == ["spy": "open: "])
}

@MainActor @Test func onlyStageFilesAndInstalledAddonFilesHaveAnAddress() {
  let served = StageFiles(
    directory: URL(filePath: "/stage"), addons: URL(filePath: "/addons"),
    pictures: URL(filePath: "/pictures"))
  #expect(served.resolve("/index.html")?.file.path == "/stage/index.html")
  #expect(served.resolve("/addons/lamp/3/parts/a.glb")?.file.path == "/addons/lamp/parts/a.glb")
  #expect(served.resolve("/photos/a1.jpg")?.file.path == "/pictures/photos/a1.jpg")
  for path in [
    "/photos/a1.txt", "/other/a1.jpg", "/photos/.a.jpg", "/photos/../a.jpg", "/photos/sub/a.jpg",
    "/addons/lamp/3/../../../etc/a.json", "/addons/lamp/main.js", "/other.js", "/addons/../1/a.js",
    "/addons/lamp/3/readme.md", "/addons/.incoming-1/2/main.js",
  ] { #expect(served.resolve(path) == nil, "\(path)") }
}

@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func theStageMeasuresAPropBeforeItAppears() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  try staged.install(
    "crate",
    module: """
      export default ({ THREE }) => {
        const root = new THREE.Group()
        root.add(new THREE.Mesh(new THREE.BoxGeometry(2, 1, 1), new THREE.MeshBasicMaterial()))
        root.children[0].position.y = 0.5
        return { root }
      }
      """)
  var sizes: [Box] = []
  staged.stage.measured = { sizes.append($1) }
  let state = try staged.state(after: [["avatar.prop.set", #"{"id":"crate"}"#]])
  _ = try await staged.picture([(state, seconds: 0)], at: 1)
  #expect(sizes == [try #require(Box([-1, 0, -0.5, 1, 1, 0.5]))])
}

/// Fail inside the renderer. The room must keep updating around the working cyan projector.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aRoomSurvivesItsProjectorDrawFailure() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  try staged.install(
    "hall", kind: "room",
    module: """
      export default ({ THREE }) => {
        const wall = new THREE.MeshBasicMaterial({ color: 0, toneMapped: false })
        const root = new THREE.Mesh(new THREE.PlaneGeometry(30, 30), wall)
        root.position.z = -3
        const part = new THREE.Mesh(new THREE.BoxGeometry(.32, .1, .2), new THREE.MeshBasicMaterial())
        part.position.y = .05
        let attempts = 0
        part.onBeforeRender = () => { attempts++; throw new Error('jammed') }
        const model = new THREE.Group().add(part)
        const projector = { model, outlet: new THREE.Vector3(0, .1, 0), color: new THREE.Color(1, 0, 0) }
        function update() { wall.color.g = attempts === 1 ? .4 : 0 }
        return { root, projector, update }
      }
      """)
  var state = try staged.state(after: [["avatar.use", "hall"]])
  state.show(
    try DisplayPatch(#"{"card":{"title":"Light"}}"#).applied(to: nil, sources: [], side: .right))
  let data = try await staged.picture([(state, seconds: 10)], at: 20)
  #expect(staged.stage.addonErrors == ["hall": "Projector: jammed"])
  let picture = try #require(NSBitmapImageRep(data: data))
  let wall = try #require(picture.colorAt(x: 4, y: 4))
  #expect(wall.greenComponent > 0.5 && wall.redComponent < 0.1)
  let cyan = (235..<255).contains { y in
    (390..<430).contains { x in
      guard let color = picture.colorAt(x: x, y: y) else { return false }
      return color.blueComponent > 0.85 && color.greenComponent > 0.8 && color.redComponent < 0.5
    }
  }
  #expect(cyan)
}

/// Only the standard material on the suspended housing can produce magenta in front of this wall.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aSuspendedProjectorKeepsTheRoomLightInFrontOfScenery() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  try staged.install(
    "booth", kind: "room", space: #"{"minX":-1,"maxX":1}"#,
    module: """
      export default ({ THREE }) => {
        const root = new THREE.Group()
        const wall = new THREE.Mesh(new THREE.PlaneGeometry(30, 30), new THREE.MeshBasicMaterial({ color: 0 }))
        wall.position.z = .5
        root.add(wall, new THREE.AmbientLight(0xffffff, 3))
        const paint = new THREE.MeshStandardMaterial({ color: 0xff00ff, roughness: 1 })
        const box = new THREE.Mesh(new THREE.BoxGeometry(.4, .14, .3), paint)
        box.position.y = .07
        const model = new THREE.Group().add(box)
        return { root, projector: { model, outlet: new THREE.Vector3(0, .14, 0) } }
      }
      """)
  var state = try staged.state(after: [["avatar.use", "booth"]])
  state.show(
    try DisplayPatch(#"{"card":{"title":"Light"}}"#).applied(to: nil, sources: [], side: .right))
  let data = try await staged.picture([(state, seconds: 10)], at: 20)
  #expect(staged.stage.addonErrors.isEmpty)
  let picture = try #require(NSBitmapImageRep(data: data))
  var magenta = 0
  for y in 180..<220 {
    for x in 380..<450 {
      let color = try #require(picture.colorAt(x: x, y: y))
      let weaker = min(color.redComponent, color.blueComponent)
      if weaker > 0.6 && weaker - color.greenComponent > 0.2 { magenta += 1 }
    }
  }
  #expect(magenta > 20)
}

/// The host retains just the most recent diagnostic for a room source.
@MainActor @Test(.enabled(if: files != nil), .timeLimit(.minutes(1)))
func aSingleRoomDiagnosticKeepsBothUpdateFailures() async throws {
  let staged = try StagedAddons()
  defer { staged.close() }
  try staged.install(
    "hall", kind: "room",
    module: """
      export default ({ THREE }) => {
        const part = new THREE.Mesh(new THREE.BoxGeometry(.32, .1, .2), new THREE.MeshBasicMaterial())
        part.position.y = .05
        const model = new THREE.Group().add(part)
        const projector = { model, outlet: new THREE.Vector3(0, .1, 0) }
        function update() {
          part.material = null
          throw new Error('room failed')
        }
        return { root: new THREE.Group(), projector, update }
      }
      """)
  let state = try staged.state(after: [["avatar.use", "hall"]])
  _ = try await staged.picture([(state, seconds: 0)], at: 1)
  let message = try #require(staged.stage.addonErrors["hall"])
  #expect(message.contains("Projector:") && message.contains("model"))
  #expect(message.contains("room failed"))
}
