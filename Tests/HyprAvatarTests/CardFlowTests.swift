import HyprAvatarControl
import HyprIPC
import Testing

private func card(_ json: String) throws -> Card {
  let patch = try DisplayPatch(#"{"card":\#(json)}"#)
  return try #require(try patch.applied(to: nil, sources: [], side: .right).card)
}

@Test func everyBoxOfAFlowIsAnEntry() throws {
  let shop = try card(
    #"{"flow":{"nodes":[{"id":"a","text":"Shop","shape":"round"},{"id":"b","text":"API","note":"Go","rating":"good"}],"links":[{"from":"a","to":"b","text":"HTTPS","active":true}]}}"#
  )
  #expect(shop.entries == 2 && shop.flow?.nodes.last?.rating == .good)
  #expect(shop.flow?.links.first?.active == true)
}

@Test func plainTextsAreBoxesOfAChain() throws {
  let flow = try card(#"{"flow":{"nodes":["Idea","Draft","Review"]}}"#).flow
  #expect(flow?.nodes.map(\.text) == ["Idea", "Draft", "Review"])
  #expect(flow?.links.map(\.from) == ["Idea", "Draft"])
  #expect(flow?.links.map(\.to) == ["Draft", "Review"])
}

@Test func aLinkFindsABoxByItsTextIfItHasNoID() throws {
  let flow = try card(
    #"{"flow":{"nodes":["Shop",{"text":"API"}],"links":[{"from":"API","to":"Shop"}]}}"#
  ).flow
  #expect(flow?.links.map(\.from) == ["API"])
}

/// An architecture shows how its parts are doing. Its card must stay, so that the changes glide.
@Test func aFlowStaysTheSameWhileItsStateChanges() throws {
  let before = try card(
    #"{"text":"12:04","flow":{"nodes":["a",{"text":"b","note":"3 ms"}],"links":[{"from":"a","to":"b"}]}}"#
  )
  let after = try card(
    #"{"text":"12:05","flow":{"nodes":["a",{"text":"b","note":"9 s","rating":"bad"}],"links":[{"from":"a","to":"b","active":true}]}}"#
  )
  #expect(before.source == after.source)
  #expect(try card(#"{"flow":{"nodes":["a","c"]}}"#).source != before.source)
}

@Test(arguments: [
  (#"{"flow":{"nodes":[]}}"#, "nodes as a list of 1 to 12"),
  (#"{"flow":{"nodes":[{"id":"a"}]}}"#, "text of nodes"),
  (#"{"flow":{"nodes":["a","a"]}}"#, "two nodes are called a"),
  (#"{"flow":{"nodes":["a","b"],"links":[{"from":"a","to":"c"}]}}"#, "Unknown node c"),
  (#"{"flow":{"nodes":["a","b"],"links":[{"from":"a"}]}}"#, "to of links"),
  (#"{"flow":{"nodes":["a","b"],"links":[{"from":"a","to":"a"}]}}"#, "leads back to itself"),
  (#"{"flow":{"nodes":[{"text":"a","shape":"star"}]}}"#, "box, round, decision, store"),
  (#"{"flow":{"nodes":["a"]},"items":["b"]}"#, "only one of"),
])
func aFaultyFlowNamesItsFault(_ json: String, _ reason: String) {
  let error = #expect(throws: CommandError.self) { try card(json) }
  #expect(error?.message.contains(reason) == true, "\(error?.message ?? "")")
}
