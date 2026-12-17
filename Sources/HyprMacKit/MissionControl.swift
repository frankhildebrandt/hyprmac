import Foundation

struct MissionControl: Equatable {
  struct Space: Equatable {
    let id: UInt64
    let uuid: String
    let current: Bool
  }

  let displays: [String: [Space]]

  var current: [String: String] {
    displays.compactMapValues { $0.first(where: \.current)?.uuid }
  }

  /// A pending cross-display move must not restore a window from an inactive native Space.
  func inactiveRelocations(_ sources: [String: NativeDesktop]) -> Set<String> {
    Set(
      sources.compactMap { id, source in
        let inactive = displays[source.display]?.contains { $0.uuid == source.uuid && !$0.current }
        return inactive == true ? id : nil
      })
  }

  func screen(for memberships: [UInt64], near display: String) -> NativeDesktop? {
    guard memberships.count == 1, let id = memberships.first else { return nil }
    let matches = displays.compactMapValues { $0.first { $0.id == id } }
    if let match = matches[display] { return NativeDesktop(display: display, uuid: match.uuid) }
    guard matches.count == 1, let (key, space) = matches.first else { return nil }
    return NativeDesktop(display: key, uuid: space.uuid)
  }

  init?(_ rows: [[String: Any]], displays: Set<String>, separate: Bool = true) {
    var result: [String: [Space]] = [:]
    for row in rows {
      guard let display = row["Display Identifier"] as? String,
        let current = row["Current Space"] as? [String: Any],
        let selected = current["ManagedSpaceID"] as? NSNumber,
        let values = row["Spaces"] as? [[String: Any]]
      else { return nil }
      guard result[display] == nil else { return nil }
      var ids = Set<UInt64>()
      var uuids = Set<String>()
      var spaces: [Space] = []
      for value in values {
        guard let type = value["type"] as? Int,
          let id = value["ManagedSpaceID"] as? NSNumber,
          ids.insert(id.uint64Value).inserted
        else { return nil }
        guard type == 0 else { continue }
        guard let uuid = value["uuid"] as? String, !uuid.isEmpty,
          uuids.insert(uuid).inserted
        else { return nil }
        spaces.append(Space(id: id.uint64Value, uuid: uuid, current: id == selected))
      }
      guard ids.contains(selected.uint64Value) else { return nil }
      result[display] = spaces
    }
    if result.count == 1, let (key, spaces) = result.first,
      !separate || (displays.count == 1 && key == "Main")
    {
      result = Dictionary(uniqueKeysWithValues: displays.map { ($0, spaces) })
    }
    guard Set(result.keys) == displays else { return nil }
    self.displays = result
  }
}
