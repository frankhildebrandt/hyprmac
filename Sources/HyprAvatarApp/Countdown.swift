import Foundation
import HyprAvatarControl
import HyprIPC

/// The running timer of the card on the display. It keeps its end while the app restarts.
package struct Countdown: Codable, Equatable, Sendable {
  /// What happens to a running countdown when its card is shown again.
  package enum Start { case goesOn, againWhenOver, again }

  let source: String
  package let ends: Date

  /// Another card always starts from the beginning.
  init?(_ display: Display?, after last: Countdown?, start: Start, now: Date = .now) {
    guard let display, let timer = display.card?.timer else { return nil }
    source = display.source
    let current = last.flatMap { $0.source == display.source ? $0.ends : nil }
    let kept =
      switch start {
      case .goesOn: current
      case .againWhenOver: current.flatMap { $0 > now ? $0 : nil }
      case .again: Date?.none
      }
    ends = kept ?? now.addingTimeInterval(timer.seconds)
  }

  /// The page has its own clock and only gets the time that is left.
  func message(_ now: Date) -> Message { ["remaining": max(-60, ends.timeIntervalSince(now))] }
}
