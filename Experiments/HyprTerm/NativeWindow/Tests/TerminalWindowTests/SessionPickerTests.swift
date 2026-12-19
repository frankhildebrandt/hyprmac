import Foundation
import TerminalWindow
import Testing

@Test @MainActor
func sessionPickerFindsBackgroundProgramsAndFoldersAcrossAllWindows() {
  let a = TerminalSessionInfo(id: UUID(), number: 1, state: .current)
  let b = TerminalSessionInfo(id: UUID(), number: 2, state: .background)
  let c = TerminalSessionInfo(id: UUID(), number: 3, state: .open)
  let picker = SessionPicker(sessions: [a, b, c])
  picker.describe(b.id, program: "nvim", directory: "/Code/Büro")
  picker.describe(c.id, program: "nvim", directory: "/Code/Test")
  #expect(picker.matches.map(\.id) == [b.id, c.id, a.id])
  #expect(picker.selection == b.id)
  picker.query = " NVIM  buro  "
  #expect(picker.matches.map(\.id) == [b.id])
  #expect(picker.matches.first?.state == .background)
  picker.query = "#3"
  #expect(picker.selection == c.id)
  picker.query = "no such folder"
  #expect(picker.matches.isEmpty)
  #expect(picker.selection == nil)
}

@Test @MainActor
func keyboardSelectionTracksIdentityAsSessionsLeaveThePicker() {
  let a = TerminalSessionInfo(id: UUID(), number: 1, state: .background)
  let b = TerminalSessionInfo(id: UUID(), number: 2, state: .open)
  let c = TerminalSessionInfo(id: UUID(), number: 3, state: .current)
  let picker = SessionPicker(sessions: [a, b, c])
  picker.move(by: -1)
  #expect(picker.selection == c.id)
  picker.move(by: 1)
  #expect(picker.selection == a.id)
  picker.move(by: 1)
  picker.remove(a.id)
  #expect(picker.selection == b.id)
  picker.remove(b.id)
  #expect(picker.selection == nil)
  picker.move(by: 1)
  #expect(picker.selection == c.id)
  picker.query = "unknown"
  picker.move(by: -1)
  #expect(picker.selection == nil)
  picker.query = "#3"
  #expect(picker.selection == c.id)
}
