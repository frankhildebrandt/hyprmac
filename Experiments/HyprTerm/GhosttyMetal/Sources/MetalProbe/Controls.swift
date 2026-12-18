import Foundation
import Pattern
import VTSession

package enum Mismatch: Error, Equatable {
  case cursor, color, unicode
  case snapshot, reference, continuation, live, primary, history, resize, bytes
}

extension Frame {
  /// Render counterexamples independently of both the snapshot and the live reference.
  package func checkControls(_ pattern: Pattern) throws {
    let terminal = try Terminal()
    let renderer = try Renderer(terminal)
    terminal.write(Data(pattern.ready.utf8) + pattern.before + pattern.after)
    terminal.write(Data("\u{1B}[?25l".utf8))
    let hidden = try renderer.draw()
    guard cell(16, 8).allSatisfy({ $0 == 0xFFFF_FFFF }),
      hidden.cell(16, 8).allSatisfy({ $0 == 0xFF00_0000 }),
      cell(17, 8) == hidden.cell(17, 8)
    else { throw Mismatch.cursor }
    let alternative = "\u{1B}[1;6H \u{1B}[38;2;255;96;32;48;2;24;80;128mΨ語\u{1B}[0m"
    terminal.write(Data(alternative.utf8))
    let changed = try renderer.draw()
    guard cell(5, 0).allSatisfy({ $0 == 0xFF18_5080 }),
      cell(5, 0) != changed.cell(5, 0),
      cell(0, 0).contains(0xFFFF_6020)
    else { throw Mismatch.color }

    guard cell(6, 0) == hidden.cell(6, 0), cell(6, 0) != changed.cell(6, 0),
      wideGlyph == hidden.wideGlyph, wideGlyph != changed.wideGlyph
    else { throw Mismatch.unicode }
  }

  private var wideGlyph: [UInt32] { cell(7, 0) + cell(8, 0) }
}
