import Foundation
import Testing

@testable import HyprMacKit

private func tool(_ name: String) throws -> Object {
  try #require(Command.all.first { $0.tool == name }?.schema)
}

private func field(_ tool: Object, _ path: String...) throws -> Object {
  var schema = try #require(tool["inputSchema"] as? Object)
  for key in path {
    schema = try #require((schema["properties"] as? Object)?[key] as? Object)
  }
  return schema
}

@Test func theDisplayExplainsWhenToChooseEachCardAndChart() throws {
  let display = try tool("avatar_display_set")
  let summary = try #require(display["description"] as? String)
  let card = try field(display, "display", "card")
  let fields = try #require(card["properties"] as? Object)
  let kind = try field(display, "display", "card", "chart", "kind")
  let charts = try #require(kind["enum"] as? [String])
  let choices = [
    "title for a headline", "text for a quote", "items for lists", "number for one result",
    "tiles for several KPIs", "steps for task states", "columns for arguments",
    "table for exact values", "code for source lines", "timer for a countdown",
    "pictures for comparing", "flow for processes", "timeline for dated events",
    "chart for data", "picture for an illustration", "qr for a link",
    "board for who has to act", "matrix for what has been checked",
    "changes for measurements before and after", "decisions for open questions",
    "sequence for calls between systems", "song for its sections",
    "bars for comparisons", "line for trends", "ring for shares", "waterfall for gains and losses",
    "heatmap for a grid", "funnel for retention by stage", "scatter for paired values",
  ]
  let formats = Set(fields.keys).subtracting(["accent", "bullets", "label", "lead"])
  #expect(Set(choices.map { String($0.prefix { $0 != " " }) }) == formats.union(charts))
  for choice in choices {
    #expect(summary.contains(choice))
  }
}
