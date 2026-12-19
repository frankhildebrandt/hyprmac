import Foundation
import TerminalWindow
import Testing
import VTSession

private func surface(_ text: String, columns: Int = 80, rows: Int = 4) throws -> (Terminal, Grid) {
  let terminal = try Terminal()
  let grid = try #require(
    Grid(
      width: columns * 10 + 24, height: rows * 20 + 20,
      scale: 1, cellWidth: 10, cellHeight: 20))
  try terminal.resize(columns: grid.columns, rows: grid.rows)
  terminal.write(Data(text.utf8))
  return (terminal, grid)
}

@Test func aVisibleWebAddressIsClickableOnlyInsideItsCells() throws {
  let url = "https://example.org/a?name=2&k=3#item"
  let (terminal, grid) = try surface("See \(url) now")
  for column in 0..<80 {
    let link = try grid.link(x: Double(grid.left + column * 10 + 1), y: 12, in: terminal)
    if (4..<(4 + url.count)).contains(column) {
      #expect(link?.address == url)
      #expect(link?.needsConfirmation == false)
    } else {
      #expect(link == nil)
    }
  }
  #expect(try grid.link(x: 70, y: 9, in: terminal) == nil)
  #expect(try grid.link(x: 70, y: 30, in: terminal) == nil)
  #expect(try grid.link(x: .infinity, y: 12, in: terminal) == nil)
  #expect(try terminal.selectedText() == nil)
}

@Test func aLongAddressFollowsSoftWrapsAcrossTheViewportAndHistory() throws {
  let link = "https://example.net/another/path?id=2"
  let (terminal, grid) = try surface(link + "\r\nend", columns: 12, rows: 3)
  #expect(try grid.link(x: 23, y: 11, in: terminal)?.address == link)
  #expect(try grid.link(x: 13, y: 31, in: terminal)?.address == link)
  #expect(try grid.link(x: 13, y: 51, in: terminal) == nil)
  #expect(try terminal.scrollToTop())
  #expect(try grid.link(x: 33, y: 11, in: terminal)?.address == link)
  #expect(try grid.link(x: 12, y: 51, in: terminal)?.address == link)
  #expect(try grid.link(x: 132, y: 51, in: terminal) == nil)
  let (other, second) = try surface("https://a.co\r\nntact", columns: 12)
  #expect(try second.link(x: 33, y: 11, in: other)?.address == "https://a.co")
  #expect(try second.link(x: 33, y: 31, in: other) == nil)
}

private func osc(_ url: String, _ label: String) -> String {
  "\u{1B}]8;id=test;\(url)\u{1B}\\\(label)\u{1B}]8;;\u{1B}\\"
}

@Test func explicitTerminalLinksUseTheirActualDestinationAndWarnForDisguisedText() throws {
  let target = "https://example.net/actual?x=3"
  for label in ["Show docs", "https://pretend.org", target] {
    let (terminal, grid) = try surface(osc(target, label))
    for index in [0, 4, label.count - 1] {
      let link = try grid.link(x: Double(13 + index * 10), y: 12, in: terminal)
      #expect(link?.address == target)
      #expect(link?.needsConfirmation == (label != target))
    }
    #expect(try grid.link(x: Double(13 + label.count * 10), y: 12, in: terminal) == nil)
  }
}

@Test func rejectNonWebLinksEvenWhenTheLabelLooksLikeAURL() throws {
  for target in [
    "file:///tmp/x", "javascript:alert(1)", "ssh://example.org", "example.org",
    "https://user@example.com", "https://host:99999/", "http://localhost:0", "t3code://thread",
  ] {
    let (terminal, grid) = try surface(osc(target, "https://example.com/visible"))
    #expect(try grid.link(x: 33, y: 14, in: terminal) == nil)
  }
}

@Test func linksAreResolvedInsideProseAndIgnoreUnbalancedClosingPunctuation() throws {
  for (left, url, right) in [
    ("(", "https://example.net/wiki/Rust_(language)", ")."),
    ("[Manual](", "https://example.net/a(b)?foo=1#test", ")"),
    ("<", "http://[::1]:8080/x", ">"),
    ("\"", "http://localhost:3000/", "\","),
    ("`", "https://host.test:443/a", "`"),
    ("", "HTTPS://example.org/a", "…"),
  ] {
    let (terminal, grid) = try surface(left + url + right)
    let target = try grid.link(x: Double(13 + 10 * (left.count + 3)), y: 12, in: terminal)
    #expect(target?.address == url)
    if !left.isEmpty { #expect(try grid.link(x: 13, y: 12, in: terminal) == nil) }
    #expect(
      try grid.link(x: Double(13 + 10 * (left.count + url.count)), y: 12, in: terminal) == nil)
  }
  for value in [
    "nothttps://a.org", "mailto:http://bad", "file:///https://test.org", "https://a@b.org/path",
  ] {
    let (terminal, grid) = try surface(value)
    #expect(try grid.link(x: 100, y: 15, in: terminal) == nil)
  }
}

@Test func linksOnWideOrCombiningGlyphsUseScreenCellsInsteadOfStringOffsets() throws {
  let link = "https://a.co/界cafe\u{301}/more"
  let address = try #require(URL(string: link)?.absoluteString)
  let (terminal, grid) = try surface("界 (\(link)).", columns: 19)
  for (column, row) in [(4, 0), (17, 0), (18, 0), (0, 1), (6, 1)] {
    let hit = try grid.link(x: Double(13 + 10 * column), y: Double(11 + 20 * row), in: terminal)
    #expect(hit?.address == address)
  }
  let (soft, narrow) = try surface(link, columns: 14)
  #expect(try narrow.link(x: 13, y: 31, in: soft)?.address == address)
  #expect(try narrow.link(x: 23, y: 31, in: soft)?.address == address)
  #expect(try narrow.link(x: 13, y: 11, in: soft)?.address == address)
  #expect(try narrow.link(x: 143, y: 11, in: soft) == nil)
  let (labeled, labelGrid) = try surface(osc("https://example.net", "界"))
  #expect(try labelGrid.link(x: 23, y: 11, in: labeled)?.needsConfirmation == true)
}

@Test func explicitTerminalLinksKeepTheirBoundsNextToOrdinaryWebAddresses() throws {
  let target = "https://example.net/docs"
  let plain = "https://other.example/path"
  let (terminal, grid) = try surface(plain + osc(target, target) + ".")
  #expect(try grid.link(x: 15, y: 12, in: terminal)?.address == plain)
  let explicit = try #require(try grid.link(x: Double(13 + 10 * plain.count), y: 12, in: terminal))
  #expect(explicit.address == target)
  #expect(!explicit.needsConfirmation)
  #expect(try grid.link(x: Double(13 + 10 * (target + plain).count), y: 12, in: terminal) == nil)
  let (other, second) = try surface(osc(target, "Open " + target))
  #expect(try second.link(x: 83, y: 12, in: other)?.needsConfirmation == true)
}
