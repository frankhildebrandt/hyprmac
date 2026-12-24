import HyprIPC

/// A project of the configuration that the stage can watch by itself.
package struct WatchPlan: Equatable, Sendable {
  /// Ends watching, so no project can have this name.
  package static let off = "off"
  private static let count = 1...10
  /// These names go into a query, so nothing else may stand in them.
  private static let repositoryPattern = "^[A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100}$"
  private static let jiraPattern = "^[A-Z][A-Z0-9_]{1,29}$"

  package let name: String
  /// The repositories on GitHub with their owners.
  package let repositories: [String]
  /// The keys of the projects in Jira.
  package let jira: [String]

  package init(_ name: String, _ json: String) throws {
    guard ScenePatch.matches(name, ScenePatch.idPattern), name != Self.off else {
      throw CommandError("Expected a name of letters and digits for a watch, but not off")
    }
    self.name = name
    var fields = try ObjectFields(AddonFunction.decode(json), in: "watch")
    let (github, jira) = (fields.take("github"), fields.take("jira"))
    try fields.finish()
    guard github != nil || jira != nil else {
      throw CommandError("A watch needs github, jira or both")
    }
    repositories = try Self.names(github, "github", Self.repositoryPattern, "octo/tea")
    self.jira = try Self.names(jira, "jira", Self.jiraPattern, "TEA")
    /// Their tasks would have the same names on the wall.
    guard Set(repositories.map { $0.split(separator: "/")[1] }).count == repositories.count else {
      throw CommandError("A watch cannot hold two repositories of the same name")
    }
  }

  /// A service that the project does not use has no names.
  private static func names(
    _ value: Any?, _ field: String, _ pattern: String, _ example: String
  ) throws -> [String] {
    guard let value else { return [] }
    guard let list = value as? [String], count ~= list.count,
      list.allSatisfy({ ScenePatch.matches($0, pattern) })
    else {
      throw CommandError(
        "Expected \(field) as a list of 1 to \(count.upperBound) names such as \(example)")
    }
    return list
  }
}
