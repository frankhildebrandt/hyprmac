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

@Test func aPercentageOnACardAndBackgroundProgressUseDifferentScales() throws {
  let display = try tool("avatar_display_set")
  let summary = try #require(display["description"] as? String)
  #expect(summary.contains("avatar_notice_set"))
  let number = try field(display, "display", "card", "number")
  let help = try #require(number["description"] as? String)
  #expect(help.contains(#"{"value":75,"unit":"%"}"#))
  let notice = try tool("avatar_notice_set")
  let progress = try #require(notice["description"] as? String)
  #expect(progress.contains("0.75 for 75%"))
  #expect(progress.contains("same id"))
}

@Test func theFlowHelpExplainsWhichMermaidDiagramsNeedAnImage() throws {
  let flow = try field(tool("avatar_display_set"), "display", "card", "flow")
  let forms = try #require(flow["anyOf"] as? [Object])
  let mermaid = try #require(forms.first { $0["type"] as? String == "string" })
  let help = try #require(mermaid["description"] as? String)
  #expect(help.contains("flowchart or graph"))
  #expect(help.contains("12 boxes and 24 arrows"))
  #expect(help.contains("box labels and IDs to 40 characters"))
  #expect(help.contains("arrow labels to 24 characters"))
  #expect(help.contains("A box cannot link to itself"))
  #expect(help.contains("display.file"))
}

@Test func theChartHelpDistinguishesTotalsAndRequiredSeries() throws {
  let chart = try field(tool("avatar_display_set"), "display", "card", "chart")
  let help = try #require(chart["description"] as? String)
  #expect(help.contains("Start a waterfall with value"))
  #expect(help.contains("total=true without value"))
  #expect(help.contains("heatmap requires series"))
  #expect(help.contains("funnel needs 2 to 8 nonnegative values"))
  #expect(help.contains("scatter plot takes 2 to 24 points"))
  #expect(help.contains("requires series with 2 or 3 names"))
  #expect(help.contains("x and y axes"))
  #expect(help.contains("omit unit"))
  #expect(help.contains("[x, y, size]"))
  #expect(help.contains("size must be nonnegative"))
}

@Test func slidesExplainHowToTimeCommandsAndKeepDottedExamples() throws {
  let deck = try tool("avatar_deck_open")
  let summary = try #require(deck["description"] as? String)
  #expect(summary.contains("12 commands"))
  #expect(summary.contains("separate slides"))
  #expect(summary.contains("avatar_deck_go"))
  let slides = try field(deck, "deck", "slides")
  let help = try #require(slides["description"] as? String)
  #expect(help.contains("Before the first file or card there is no display"))
  #expect(help.contains("zoom"))
  #expect(help.contains("only with directions such as commands"))
  #expect(help.contains("avatar_display_set"))
  let slide = try #require((slides["items"] as? Object)?["properties"] as? Object)
  let commands = try #require((slide["commands"] as? Object)?["description"] as? String)
  #expect(commands.contains(#"["avatar.light", "stage"]"#))
  #expect(commands.contains("avatar.prop.call"))
}

@Test func sceneHelpSeparatesRoomSelectionLightingAndExpression() throws {
  let scene = try #require(tool("avatar_scene_set")["description"] as? String)
  for choice in ["avatar_light", "avatar_mood", "avatar_use"] {
    #expect(scene.contains(choice))
  }
  let light = try #require(tool("avatar_light")["description"] as? String)
  for preset in ["holodeck", "day", "studio", "evening", "stage", "night"] {
    #expect(light.contains(preset))
  }
  #expect(light.contains("avatar_status"))
  let use = try #require(tool("avatar_use")["description"] as? String)
  #expect(use.contains("axo"))
  #expect(use.contains("construct"))
  #expect(use.contains("props and lighting"))
}

@Test func theStageHelpDistinguishesTheCurrentAndConfiguredDesign() throws {
  let status = try #require(tool("avatar_status")["description"] as? String)
  for hint in ["design", "display", "avatar_addon_list", "avatar_prop_list"] {
    #expect(status.contains(hint))
  }
  let reset = try #require(tool("avatar_scene_reset")["description"] as? String)
  #expect(reset.contains("configured"))
  #expect(reset.contains("design"))
  #expect(reset.contains("notices"))
}

@Test func theCommandLineAndMCPExplainHowToSwitchCardDesigns() throws {
  let use = try #require(Command.all.first { $0.name == "avatar.use" })
  let help = try #require(use.schema["description"] as? String)
  #expect(use.description.contains("avatar.addon.list"))
  #expect(help.contains("avatar_addon_list"))
  for text in [use.description, help] {
    #expect(text.contains("company design"))
    #expect(text.contains("all cards"))
    #expect(text.contains("hologram restores"))
  }
}

@Test func theAgentCanDiscoverBoardControlsAndCustomGestures() throws {
  let props = try #require(tool("avatar_prop_list")["description"] as? String)
  for hint in ["writable board", "onStage", "avatar_prop_set", "avatar_prop_call"] {
    #expect(props.contains(hint))
  }
  let gesture = try #require(tool("avatar_gesture")["description"] as? String)
  #expect(gesture.contains("avatar_addon_list"))
  #expect(gesture.contains("avatar_addon_call"))
  let addons = try #require(tool("avatar_addon_list")["description"] as? String)
  #expect(addons.contains("onStage"))
  #expect(addons.contains("avatar_use"))
  #expect(addons.contains("designs"))
  #expect(addons.contains("avatar_addon_call"))
  #expect(addons.contains("avatar_prop_list"))
}

@Test func avatarDescriptionsFitTheAppCatalog() {
  func check(_ text: String, _ name: String) {
    #expect(text.utf8.count <= 1024, "\(name)")
    #expect(text.rangeOfCharacter(from: .controlCharacters) == nil, "\(name)")
  }

  func visit(_ value: Any, _ name: String) {
    if let object = value as? Object {
      if let text = object["description"] as? String { check(text, name) }
      for (key, child) in object { visit(child, name + "." + key) }
    } else if let list = value as? [Any] {
      for child in list { visit(child, name) }
    }
  }

  for command in Command.all where command.name.hasPrefix("avatar.") {
    check(command.description, command.name)
    visit(command.schema, command.tool)
  }
}
