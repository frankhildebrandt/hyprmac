import Foundation
import HyprVoice
import Testing

private final class ModelMock: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    guard let url = request.url else { return }
    #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    #expect(request.value(forHTTPHeaderField: "Cookie") == nil)
    let size = url.lastPathComponent == "short" ? 1 : 300_000
    let response = HTTPURLResponse(
      url: url, statusCode: url.lastPathComponent == "missing" ? 404 : 200,
      httpVersion: "HTTP/1.1", headerFields: ["Content-Length": String(size)])!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(repeating: 1, count: size))
    client?.urlProtocolDidFinishLoading(self)
  }
}

@Test(.timeLimit(.minutes(1))) func transfersReportProgressAndNeverPublishErrorPagesOrPartialFiles()
  async throws
{
  for name in ["file", "short", "missing", "oversize"] {
    let count = name == "oversize" ? 1 : 300_000
    let pack = SpeechPack("example/model", "revision", [(name, count, "")])
    let output = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: output) }
    let file = try #require(pack.files.first)
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [ModelMock.self]
    let (progress, feed) = AsyncStream<Int>.makeStream()
    do {
      try await ModelDownload.transfer(file, to: output, configuration: configuration) {
        feed.yield($0)
      }
      #expect(name == "file")
      #expect(try Data(contentsOf: output).count == count)
      feed.finish()
      let updates = await progress.reduce(into: [Int]()) { $0.append($1) }
      #expect(updates.last == count)
    } catch {
      #expect(name != "file")
      #expect(!FileManager.default.fileExists(atPath: output.path))
    }
  }
}
