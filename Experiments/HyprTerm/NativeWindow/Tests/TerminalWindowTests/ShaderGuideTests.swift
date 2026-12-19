import Foundation
import TerminalWindow
import Testing

private let repository = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../../../..").standardizedFileURL

@Test(arguments: ["Docs", "site/docs/en"])
func theShaderGuideListsEveryMotifWithItsActualControls(_ folder: String) throws {
  let file = repository.appending(path: folder).appending(path: "HyprTermShaders.md")
  let guide = try String(contentsOf: file, encoding: .utf8)
  let rows = guide.split(whereSeparator: \.isNewline).filter { $0.hasPrefix("| `") }
  let effects = WindowSettings.BackgroundShader.allCases.filter(\.isEffect)
  try #require(rows.count == effects.count)
  for effect in effects {
    let row = try #require(rows.first { $0.contains("`\(effect.rawValue)`") })
    for control in effect.parameters.dropFirst(2) {
      let range = "\(number(control.range.lowerBound))–\(number(control.range.upperBound))"
      let label = "`\(control.name)` · `\(number(control.initial))` (\(range))"
      #expect(row.contains(label))
    }
  }
}

private func number(_ value: Double) -> String {
  value.rounded() == value ? String(Int(value)) : String(value)
}
