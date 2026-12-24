import HyprAvatarControl
import HyprIPC

/// The project that the stage watches.
package struct StageWatch: Codable, Equatable, Sendable {
  let project: String
  /// The name of the card that shows its work. Missing until the first answer.
  fileprivate(set) var wall: String?
}

extension StageState {
  /// Whether the display shows the wall and nothing of somebody else.
  var showsWall: Bool { display != nil && display?.source == watch?.wall }

  /// off ends watching, and the wall goes with it.
  mutating func watch(_ name: String, of plans: [WatchPlan]) throws {
    guard name == WatchPlan.off || plans.contains(where: { $0.name == name }) else {
      let names = plans.map(\.name).joined(separator: ", ")
      throw CommandError(
        names.isEmpty
          ? "There is no project to watch. Add watch(name, { github = { ... } }) to the Lua configuration."
          : "Unknown project \(name). Expected one of \(names) or off")
    }
    guard name != watch?.project else { return }
    endWatch()
    if name != WatchPlan.off { watch = StageWatch(project: name) }
  }

  /// A project may have left the configuration.
  mutating func keepWatch(of plans: [WatchPlan]) {
    if !plans.contains(where: { $0.name == watch?.project }) { endWatch() }
  }

  /// After a restart the old wall would look current.
  mutating func takeDownWall() {
    if showsWall { show(nil) }
    watch?.wall = nil
  }

  private mutating func endWatch() {
    takeDownWall()
    watch = nil
  }

  /// Another display and a talk go first. The wall comes back when they are over.
  mutating func hang(_ wall: Message) throws {
    guard watch != nil, deck == nil, display == nil || showsWall else { return }
    var fields = wall
    if display == nil { fields["size"] = Display.Size.large.rawValue }
    let next = try DisplayPatch(Wire.encode(fields)).applied(
      to: display, sources: [], side: freeSide)
    show(next)
    watch?.wall = next.source
  }
}
