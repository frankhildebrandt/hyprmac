import Foundation
import HyprIPC
import Testing

@Test(.timeLimit(.minutes(1))) func voiceLinksIdentifyBothProcessesAndPreserveMessagesAcrossReads()
  async throws
{
  let directory = Endpoint.desktop.directory(session: UUID())
  defer { try? FileManager.default.removeItem(at: directory) }
  let (accepted, feed) = AsyncStream<LocalChannel>.makeStream()
  let verify: LocalChannel.Check = { fd in
    #expect(VoicePeer.process(fd) != nil)
    #expect(!VoicePeer.desktop.accepts(fd))
    #expect(!VoicePeer.voice.accepts(fd))
    return true
  }
  let server = try LocalChannel.listen(directory: directory, verify: verify) { feed.yield($0) }
  defer { server.stop() }
  let client = try await LocalChannel.connect(directory: directory, verify: verify)
  var connections = accepted.makeAsyncIterator()
  let received = await connections.next()
  let remote = try #require(received)
  let long = String(repeating: "Wörter 🎙", count: 9500)
  for line in ["start", long, "stop"] { client.send(line) }
  var input = remote.lines.makeAsyncIterator()
  for line in ["start", long, "stop"] { #expect(await input.next() == line) }
  remote.send("done")
  var output = client.lines.makeAsyncIterator()
  #expect(await output.next() == "done")
  remote.close()
  #expect(await output.next() == nil)
}

@Test(.timeLimit(.minutes(1))) func voiceLinksRejectUnverifiedPeersBeforeExchangingAnyData()
  async throws
{
  let directory = Endpoint.desktop.directory(session: UUID())
  defer { try? FileManager.default.removeItem(at: directory) }
  let server = try LocalChannel.listen(
    directory: directory, verify: { _ in false },
    accept: { _ in Issue.record("Accepted an unverified HyprVoice process") })
  defer { server.stop() }
  let channel = try await LocalChannel.connect(directory: directory, verify: { _ in true })
  defer { channel.close() }
  for await _ in channel.lines { Issue.record("Unexpected reply") }
  await #expect(throws: CommandError.self) {
    try await LocalChannel.connect(directory: directory, verify: { _ in false })
  }
}

@Test func bothDictationPeerRulesCompileAndRejectInvalidTeams() {
  for peer in [VoicePeer.voice, .desktop] {
    #expect(peer.requirement(team: "ABCDE12345") != nil)
    #expect(peer.requirement(team: "") == nil)
    #expect(peer.requirement(team: "untrusted\"") == nil)
  }
}
