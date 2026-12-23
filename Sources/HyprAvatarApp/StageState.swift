import Foundation
import HyprAvatarControl
import HyprIPC

/// Everything the stage shows. The page always receives the whole state and only draws it.
package struct StageState: Codable, Equatable, Sendable {
  package struct Cue: Codable, Equatable, Sendable {
    package let name: Gesture
    /// A new number plays the same gesture again.
    package let serial: Int
  }

  package struct Presenter: Codable, Equatable, Sendable {
    package var x = 0.0
    package var z = 0.0
    package var yaw = 0.0
    package var gesture: Cue?
    package init() {}
  }

  /// A figure or a room with the address of its module. Built-in ones have none.
  package struct Source: Codable, Equatable, Sendable {
    package static let axo = Source(addon: "axo")
    package static let construct = Source(addon: "construct")

    package let addon: String
    package let source: String?

    package init(addon: String, source: String? = nil) {
      self.addon = addon
      self.source = source
    }

    /// The current version of the add-on, or nil if it is gone.
    fileprivate func updated(_ addons: [String: Addon]) -> Source? {
      if source == nil { return self }
      return addons[addon].map { Source(addon: addon, source: $0.source) }
    }
  }

  package private(set) var room: Room
  /// Stays when the light changes.
  package var photo: Photo?
  package var display: Display?
  package private(set) var avatar = Presenter()
  package private(set) var figure = Source.axo
  package private(set) var place = Source.construct
  package private(set) var props: [Prop] = []
  package private(set) var camera: CameraShot
  /// The named light, as long as no single scene change has altered it.
  package private(set) var light: String?

  package init(light: String, camera: CameraShot, lights: LightTable) throws {
    room = try lights.room(light)
    self.light = light
    self.camera = camera
  }

  /// Apply one validated command. An error leaves the state unchanged.
  package mutating func apply(
    _ args: [String], lights: LightTable, addons: [String: Addon] = [:]
  ) throws {
    let command = try AvatarCommand.validated(args)
    switch command {
    case .setScene:
      let patch = try ScenePatch(args[1])
      room = try patch.applied(to: room)
      light = nil
      if patch.clearsPhoto { photo = nil }
    case .light:
      room = try lights.room(args[1])
      light = args[1]
      if room.backdrop == Room.holodeck { photo = nil }
    case .gesture:
      guard let name = Gesture(rawValue: args[1]) else { return }
      avatar.gesture = Cue(name: name, serial: (avatar.gesture?.serial ?? 0) + 1)
    case .move:
      guard let x = Double(args[1]), let z = Double(args[2]) else { return }
      (avatar.x, avatar.z) = (x, z)
    case .turn: avatar.yaw = Double(args[1]) ?? avatar.yaw
    case .camera: camera = CameraShot(rawValue: args[1]) ?? camera
    case .use: try use(args[1], addons)
    case .setProp: try set(PropPatch(args[1]), addons)
    case .removeProp: props.remove(at: try index(of: args[1]))
    case .callProp:
      let index = try index(of: args[1])
      guard let addon = addons[props[index].addon] else { return }
      try props[index].call(args[2], args[3], of: addon)
    case .status, .resetScene, .setPhoto, .removePhoto, .setDisplay, .removeDisplay, .listProps,
      .listAddons, .installAddon,
      .removeAddon, .picture, .activate, .reload, .quit:
      break
    }
  }

  /// A new display opens where fewer props stand.
  var freeSide: Display.Side {
    props.count { $0.x > 0 } > props.count { $0.x < 0 } ? .left : .right
  }

  /// Follow installed, updated and removed add-ons.
  package mutating func refresh(_ addons: [String: Addon]) {
    figure = figure.updated(addons) ?? .axo
    place = place.updated(addons) ?? .construct
    props = props.compactMap { prop in addons[prop.addon].map(prop.updated) }
  }

  /// Bring a saved scene up to date with the lights and add-ons of today.
  package mutating func restore(_ lights: LightTable, _ addons: [String: Addon]) {
    if let name = light, let current = try? lights.room(name) { room = current }
    refresh(addons)
  }

  private mutating func use(_ id: String, _ addons: [String: Addon]) throws {
    if id == Source.axo.addon {
      figure = .axo
      return
    }
    if id == Source.construct.addon {
      place = .construct
      return
    }
    guard let addon = addons[id] else { throw CommandError("Unknown add-on " + id) }
    let source = Source(addon: id, source: addon.source)
    switch addon.manifest.kind {
    case .avatar: figure = source
    case .room:
      place = source
      if let own = try addon.manifest.light() { (room, light) = (own, nil) }
    case .prop: throw CommandError("\(id) is a prop. Place it with avatar.prop.set.")
    }
  }

  private mutating func set(_ patch: PropPatch, _ addons: [String: Addon]) throws {
    if let index = props.firstIndex(where: { $0.id == patch.id }) {
      props[index] = try patch.applied(to: props[index])
      return
    }
    let name = patch.addon ?? patch.id
    guard let addon = addons[name], addon.manifest.kind == .prop else {
      throw CommandError("Unknown prop " + name)
    }
    guard props.count < Prop.limit else {
      throw CommandError("The stage has room for \(Prop.limit) props")
    }
    props.append(try patch.applied(to: Prop(id: patch.id, addon: addon)))
  }

  private func index(of id: String) throws -> Int {
    guard let index = props.firstIndex(where: { $0.id == id }) else {
      throw CommandError("There is no prop \(id) on the stage. Place it with avatar.prop.set.")
    }
    return index
  }

  /// Everything that is visible, built-in or installed.
  var sources: [Source] {
    [figure, place] + props.map { Source(addon: $0.addon, source: $0.source) }
  }

  package func message() throws -> Message {
    try Wire.decode(String(decoding: JSONEncoder().encode(self), as: UTF8.self))
  }
}
