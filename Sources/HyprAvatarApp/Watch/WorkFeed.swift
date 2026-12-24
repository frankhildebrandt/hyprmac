import Foundation
import HyprIPC

/// What one service has said, how old that is and when to ask it again.
struct WorkFeed {
  private static let pause = 60.0
  private static let longestPause = 900.0

  /// The last answer and its time.
  private(set) var last: (report: WorkReport, taken: Date)?
  /// What the last answer has brought.
  private(set) var news: String?
  private(set) var due = Date.distantPast
  /// So many questions in a row had no answer.
  private var failures = 0
  private var failure: String?

  /// One lost answer happens. The time on the wall tells the truth anyway.
  var isStale: Bool { failures > (last == nil ? 0 : 1) }

  /// The time of the last answer when there should be a newer one.
  var silence: Date? { isStale ? last?.taken : nil }

  /// How old the news is and why there is no newer one.
  var status: Message {
    var status: Message = [:]
    status["updated"] = last?.taken.ISO8601Format()
    status["error"] = failure
    return status
  }

  /// After every failure the pause gets longer.
  mutating func arrive(_ answer: Result<WorkReport, any Error>, asked: Date) {
    news = nil
    switch answer {
    case .success(let report):
      news = last.flatMap { report.news(since: $0.report) }
      last = (report, asked)
      (failures, failure) = (0, nil)
    case .failure(let error):
      failures += 1
      failure = error.localizedDescription
    }
    due = asked + min(Self.pause * pow(2, Double(failures)), Self.longestPause)
  }
}
