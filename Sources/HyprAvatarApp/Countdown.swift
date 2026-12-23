import Foundation
import HyprAvatarControl
import HyprIPC

/// The running timer of the card on the display. It keeps its end while the app restarts.
package struct Countdown: Codable, Equatable, Sendable {
  let source: String
  package let ends: Date

  /// The same card goes on. Only when it is sent again after its end does it start from the beginning.
  init?(_ display: Display?, after last: Countdown?, isSentAgain: Bool, now: Date = .now) {
    guard let display, let timer = display.card?.timer else { return nil }
    source = display.source
    ends =
      last.flatMap {
        $0.source == display.source && ($0.ends > now || !isSentAgain) ? $0.ends : nil
      }
      ?? now.addingTimeInterval(timer.seconds)
  }

  /// The page has its own clock and only gets the time that is left.
  var message: Message { ["remaining": max(-60, ends.timeIntervalSinceNow)] }
}
