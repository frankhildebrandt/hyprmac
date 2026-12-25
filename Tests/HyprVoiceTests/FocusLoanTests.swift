import ApplicationServices
import HyprDictation
import Testing

/// Two fields in different apps. Only one of them has the keyboard focus.
@MainActor private final class Desk {
  static func field(_ pid: pid_t) -> Focus {
    let element = AXUIElementCreateApplication(pid)
    return Focus(pid: pid, window: element, field: element, selection: nil, secure: false)
  }

  let original = field(61001)
  let other = field(61002)
  var front: Focus
  var raised: [pid_t] = []
  var refusesFocus = false
  var idle = 5.0
  var pastes = 0

  init() { front = other }

  func paste() async -> Bool {
    let loan = FocusLoan(
      original: original,
      current: { self.front.pid == self.original.pid ? self.front : nil },
      previous: { self.front },
      idle: { self.idle },
      raise: {
        self.raised.append($0.pid)
        if !self.refusesFocus { self.front = $0 }
      })
    return await loan.paste {
      #expect(self.front.pid == self.original.pid)
      self.pastes += 1
      return true
    }
  }
}

@Test @MainActor func aPasteBorrowsTheFocusAndReturnsIt() async {
  let desk = Desk()
  #expect(await desk.paste())
  #expect(desk.pastes == 1)
  #expect(desk.raised == [desk.original.pid, desk.other.pid])
  #expect(desk.front.pid == desk.other.pid)
}

@Test @MainActor func aFieldThatStillHasTheFocusNeedsNoLoan() async {
  let desk = Desk()
  desk.front = desk.original
  desk.idle = 0
  #expect(await desk.paste())
  #expect(desk.raised.isEmpty)
}

@Test @MainActor func typingInAnotherWindowIsNeverInterrupted() async {
  let desk = Desk()
  desk.idle = 0
  #expect(!(await desk.paste()))
  #expect(desk.pastes == 0)
  #expect(desk.raised.isEmpty)
}

@Test @MainActor func aRefusedFocusPreventsThePasteAndLeavesTheCurrentWindowAlone() async {
  let desk = Desk()
  desk.refusesFocus = true
  #expect(!(await desk.paste()))
  #expect(desk.pastes == 0)
  #expect(desk.raised == [desk.original.pid])
}
