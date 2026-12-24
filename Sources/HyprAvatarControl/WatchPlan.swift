import HyprIPC

/// A project of the configuration that the stage can watch by itself.
package struct WatchPlan: Equatable, Sendable {
  /// Ends watching, so no project can have this name.
  package static let off = "off"
  private static let repositories = 1...10
  /// These names go into a query, so nothing else may stand in them.
  private static let repositoryPattern = "^[A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100}$"

  package let name: String
  /// The repositories on GitHub with their owners.
  package let repositories: [String]

  package init(_ name: String, _ json: String) throws {
    guard ScenePatch.matches(name, ScenePatch.idPattern), name != Self.off else {
      throw CommandError("Expected a name of letters and digits for a watch, but not off")
    }
    self.name = name
    var fields = try ObjectFields(AddonFunction.decode(json), in: "watch")
    let github = fields.take("github")
    try fields.finish()
    repositories = try Self.repositories(github)
  }

  private static func repositories(_ value: Any?) throws -> [String] {
    guard let list = value as? [String], repositories ~= list.count,
      list.allSatisfy({ ScenePatch.matches($0, repositoryPattern) })
    else {
      throw CommandError(
        "Expected github as a list of 1 to \(repositories.upperBound) names such as octo/tea")
    }
    /// Their tasks would have the same names on the wall.
    guard Set(list.map { $0.split(separator: "/")[1] }).count == list.count else {
      throw CommandError("A watch cannot hold two repositories of the same name")
    }
    return list
  }
}
