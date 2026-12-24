import HyprAvatarControl
import HyprIPC

/// Named light moods. The Lua configuration can add own ones or replace the built-in ones.
struct LightTable: Equatable, Sendable {
  static let builtIn = ["holodeck", "day", "studio", "evening", "stage", "night"]

  private var scenes: [String: String] = [
    "holodeck": ##"""
    {"backdrop":"holodeck","ambient":0.8,"spots":[
      {"id":"key","x":-2,"y":3.6,"z":2.6,"targetY":1,"color":"#fff1de","angle":36,
       "intensity":0.45,"beam":0},
      {"id":"rim","x":2.4,"y":3.2,"z":-1.6,"targetY":1,"color":"#4fc8ff","angle":42,
       "intensity":0.8,"beam":0}]}
    """##,
    "day": ##"{"backdrop":"#ffffff","ambient":1}"##,
    "studio": ##"""
    {"backdrop":"#dcebf0","ambient":0.82,"spots":[
      {"id":"key","x":-2.1,"y":3.6,"z":2.6,"targetY":1,"color":"#fff1de","angle":36,
       "intensity":0.4,"beam":0}]}
    """##,
    "evening": ##"""
    {"backdrop":"#e79a6b","ambient":0.62,"spots":[
      {"id":"sun","x":-3.4,"y":2.4,"z":1.6,"targetY":0.9,"color":"#ffb070","angle":44,
       "intensity":0.6,"beam":0.12}]}
    """##,
    "stage": ##"""
    {"backdrop":"#1a2547","ambient":0.25,"spots":[
      {"id":"key","x":-1.9,"y":3.6,"z":2.3,"targetY":0.8,"color":"#ffe2bd","angle":34,
       "intensity":0.8,"beam":0.3},
      {"id":"rim","x":2.6,"y":3.2,"z":-1.2,"targetY":0.9,"color":"#4bb8ff","angle":40,
       "intensity":0.8,"beam":0.35}]}
    """##,
    "night": ##"""
    {"backdrop":"#0b1024","ambient":0.16,"spots":[
      {"id":"moon","x":1.8,"y":4.2,"z":1.9,"targetY":0.9,"color":"#8fb6ff","angle":30,
       "intensity":0.55,"beam":0.42}]}
    """##,
  ]

  var names: [String] {
    Self.builtIn + scenes.keys.filter { !Self.builtIn.contains($0) }.sorted()
  }

  mutating func define(_ name: String, scene: String) throws {
    try AvatarCommand.validated([AvatarCommand.light.rawValue, name])
    _ = try ScenePatch(scene).applied(to: Room())
    scenes[name] = scene
  }

  func room(_ name: String) throws -> Room {
    guard let scene = scenes[name] else {
      let known = Self.builtIn.joined(separator: ", ")
      throw CommandError(
        "Unknown light " + name,
        reason: "Unknown light. Expected one of \(known) or a light of this file")
    }
    return try ScenePatch(scene).applied(to: Room())
  }
}
