import Foundation

/// A download never uses browser cookies, an API key or the dictation session.
package final class ModelDownload: NSObject, URLSessionDownloadDelegate {
  private let limit: Int
  private let progress: SpeechStorage.Progress
  private let destination: URL
  private let completion: AsyncThrowingStream<Void, Error>.Continuation

  private init(
    limit: Int, destination: URL, progress: @escaping SpeechStorage.Progress,
    completion: AsyncThrowingStream<Void, Error>.Continuation
  ) {
    self.limit = limit
    self.destination = destination
    self.progress = progress
    self.completion = completion
  }

  package static func allows(_ url: URL?) -> Bool {
    guard let url, url.scheme == "https", url.user == nil, url.password == nil, url.port == nil,
      let host = url.host?.lowercased()
    else { return false }
    return ["huggingface.co", "hf.co"].contains { host == $0 || host.hasSuffix("." + $0) }
  }

  static let fetch: SpeechStorage.Fetch = { file, destination, progress in
    try await transfer(file, to: destination, configuration: .ephemeral, progress: progress)
  }

  package static func transfer(
    _ file: SpeechPack.File, to destination: URL, configuration: URLSessionConfiguration,
    progress: @escaping SpeechStorage.Progress
  ) async throws {
    guard allows(file.url) else { throw URLError(.badURL) }
    configuration.httpCookieStorage = nil
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.timeoutIntervalForResource = 3600
    let (result, completion) = AsyncThrowingStream<Void, Error>.makeStream()
    let observer = ModelDownload(
      limit: file.size, destination: destination, progress: progress, completion: completion)
    let session = URLSession(configuration: configuration, delegate: observer, delegateQueue: nil)
    defer { session.invalidateAndCancel() }
    try Task.checkCancellation()
    session.downloadTask(with: file.url).resume()
    for try await _ in result { return }
    throw CancellationError()
  }

  package func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
  ) async -> URLRequest? {
    guard Self.allows(request.url), let url = request.url else { return nil }
    return URLRequest(url: url)
  }

  package func urlSession(
    _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
  ) {
    guard totalBytesWritten <= limit && totalBytesExpectedToWrite <= limit else {
      return downloadTask.cancel()
    }
    progress(Int(totalBytesWritten))
  }

  package func urlSession(
    _ session: URLSession, downloadTask: URLSessionDownloadTask,
    didFinishDownloadingTo location: URL
  ) {
    do {
      guard let response = downloadTask.response as? HTTPURLResponse,
        Self.allows(response.url), response.statusCode == 200,
        try location.resourceValues(forKeys: [.fileSizeKey]).fileSize == limit
      else { throw URLError(.badServerResponse) }
      try FileManager.default.moveItem(at: location, to: destination)
      completion.yield(())
      completion.finish()
    } catch { completion.finish(throwing: error) }
  }

  package func urlSession(
    _ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?
  ) {
    completion.finish(throwing: error ?? URLError(.badServerResponse))
  }
}
