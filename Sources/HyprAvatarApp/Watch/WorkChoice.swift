import Foundation

/// Picks the tasks that fit on the wall.
enum WorkChoice {
  static let limit = 12
  /// So many tasks of every lane come first, so that no lane pushes out another one.
  private static let fairShare = 3
  /// What waits for the user counts most.
  private static let priority: [WorkItem.Lane] = [.you, .review, .progress, .done]

  /// The newest numbers stand first, so that a push alone moves nothing. The news always gets a place.
  static func from(_ items: [WorkItem], news: String?) -> [WorkItem] {
    let ranked = priority.enumerated().flatMap { place, lane in
      items.filter { $0.lane == lane }.sorted { $0.updated > $1.updated }.enumerated()
        .map { rank, item in
          (item: item, order: (item.id == news ? 0 : rank < fairShare ? 1 : 2, place, rank))
        }
    }
    return ranked.sorted { $0.order < $1.order }.prefix(limit).map(\.item)
      .sorted { $0.id.compare($1.id, options: .numeric) == .orderedDescending }
  }
}
