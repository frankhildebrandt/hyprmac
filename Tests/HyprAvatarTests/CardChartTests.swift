import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":{"chart":\#(json)}}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func aChartCanHaveSeveralSeries() throws {
  let card = try card(
    #"{"kind":"bars","series":["2025","2026"],"stacked":true,"values":[{"label":"Q1","values":[2,3]},{"label":"Q2","values":[4,1.5]}]}"#
  )
  #expect(card.entries == 2 && card.chart?.stacked == true)
  #expect(card.chart?.values.map(\.values) == [[2, 3], [4, 1.5]])
}

@Test func aChartWithSeriesStaysTheSameWhileItsNumbersChange() throws {
  let chart = { (numbers: String) in
    try card(#"{"kind":"line","series":["a","b"],"values":[\#(numbers)]}"#).source
  }
  let first = try chart(#"{"label":"x","values":[1,2]},{"label":"y","values":[3,4]}"#)
  #expect(try chart(#"{"label":"x","values":[9,2]},{"label":"y","values":[3,0]}"#) == first)
  #expect(try chart(#"{"label":"x","values":[1,2]},{"label":"z","values":[3,4]}"#) != first)
}

@Test func aHeatmapHasOneColumnForEverySeries() throws {
  let hours = (0..<24).map { "\"\($0)\"" }.joined(separator: ",")
  let numbers = (0..<24).map(String.init).joined(separator: ",")
  let day =
    #"{"kind":"heatmap","series":[\#(hours)],"values":[{"label":"Mo","values":[\#(numbers)]}]}"#
  let card = try card(day)
  #expect(card.entries == 1 && card.chart?.series?.count == 24)
}

@Test func barsCanBeSolid() throws {
  let chart = { (more: String) in
    try card(#"{"kind":"bars","values":[{"label":"x","value":1}]\#(more)}"#).chart?.solid
  }
  #expect(try chart(#","solid":true"#) == true)
  #expect(try chart(#","solid":false"#) == nil && chart("") == nil)
}

@Test func aWaterfallAddsUpItsTotals() throws {
  let chart = { (tax: Int) in
    try card(
      #"{"kind":"waterfall","solid":true,"values":[{"label":"Sales","value":100},{"label":"Costs","value":-60},{"label":"Profit","total":true},{"label":"Tax","value":\#(tax)},{"label":"Rest","total":true}]}"#
    )
  }
  let first = try chart(-10)
  #expect(first.chart?.values.map(\.value) == [100, -60, 40, -10, 30])
  #expect(first.chart?.values.map(\.total) == [nil, nil, true, nil, true])
  #expect(try chart(-15).source == first.source)
}

@Test func aScatterPlacesPointsByTwoOrThreeNumbers() throws {
  let chart = { (note: Double) in
    try card(
      #"{"kind":"scatter","series":["Price","Rating","Sales"],"values":[{"label":"A","values":[200,-3,40]},{"label":"B","values":[600,\#(note),25]}]}"#
    )
  }
  #expect(try chart(4).chart?.values.map(\.values) == [[200, -3, 40], [600, 4, 25]])
  #expect(try chart(4).source == chart(5).source)
}

@Test func aFunnelShowsHowManyGoOn() throws {
  let chart = { (orders: Int) in
    try card(
      #"{"kind":"funnel","values":[{"label":"Visits","value":1000},{"label":"Orders","value":\#(orders)}]}"#
    )
  }
  #expect(try chart(40).chart?.values.map(\.value) == [1000, 40])
  #expect(try chart(40).source == chart(50).source)
}

@Test(arguments: [
  (#"{"kind":"bars","series":["a"],"values":[{"label":"x","values":[1]}]}"#, "2 to 5 names"),
  (#"{"kind":"bars","series":["a","b"],"values":[{"label":"x","values":[1]}]}"#, "x as 2 numbers"),
  (#"{"kind":"bars","series":["a","b"],"values":[{"label":"x","value":1}]}"#, "x as 2 numbers"),
  (#"{"kind":"bars","values":[{"label":"x","value":1,"values":[1,2]}]}"#, "needs series"),
  (#"{"kind":"bars","values":[{"label":"x","values":[1,2]}]}"#, "needs series"),
  (#"{"kind":"ring","series":["a","b"],"values":[{"label":"x","values":[1,2]}]}"#, "one series"),
  (#"{"kind":"funnel","values":[{"label":"x","value":1}]}"#, "2 to 8 entries"),
  (#"{"kind":"funnel","values":[{"label":"x","value":1},{"label":"y","value":-1}]}"#, "from 0"),
  (
    #"{"kind":"scatter","values":[{"label":"x","value":1},{"label":"y","value":1}]}"#,
    "scatter needs series"
  ),
  (
    #"{"kind":"scatter","unit":"km","series":["a","b"],"values":[{"label":"x","values":[1,2]},{"label":"y","values":[1,2]}]}"#,
    "units of a scatter"
  ),
  (
    #"{"kind":"scatter","stacked":true,"series":["a","b"],"values":[{"label":"x","values":[1,2]},{"label":"y","values":[1,2]}]}"#,
    "cannot be stacked"
  ),
  (
    #"{"kind":"scatter","series":["a","b","c"],"values":[{"label":"x","values":[1,2,-1]},{"label":"y","values":[1,2,3]}]}"#,
    "size of x"
  ),
  (#"{"kind":"line","solid":true,"values":[{"value":1},{"value":2}]}"#, "Only bars"),
  (#"{"kind":"bars","values":[{"label":"x","total":true}]}"#, "Only a waterfall"),
  (#"{"kind":"heatmap","values":[{"label":"x","value":1}]}"#, "heatmap needs series"),
  (
    #"{"kind":"heatmap","stacked":true,"series":["a","b"],"values":[{"label":"x","values":[1,2]}]}"#,
    "cannot be stacked"
  ),
  (
    #"{"kind":"bars","series":["a","b","c","d","e","f"],"values":[{"label":"x","values":[1,2,3,4,5,6]}]}"#,
    "2 to 5 names"
  ),
  (#"{"kind":"waterfall","values":[{"label":"x","total":true}]}"#, "begins with a value"),
  (
    #"{"kind":"waterfall","values":[{"label":"x","value":1},{"label":"y","value":1,"total":true}]}"#,
    "y takes no value"
  ),
  (
    #"{"kind":"waterfall","series":["a","b"],"values":[{"label":"x","values":[1,2]}]}"#,
    "one series"
  ),
  (#"{"kind":"bars","stacked":true,"values":[{"label":"x","value":1}]}"#, "stacked needs series"),
  (
    #"{"kind":"bars","stacked":true,"series":["a","b"],"values":[{"label":"x","values":[1,-2]}]}"#,
    "from 0"
  ),
])
func aFaultyChartNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
