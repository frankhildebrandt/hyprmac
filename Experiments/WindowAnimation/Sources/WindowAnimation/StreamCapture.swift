import QuartzCore
import ScreenCaptureKit

@MainActor
final class StreamCapture {
  private var streams: [WindowStream] = []
  private var active: ProcessSample?

  func prepare(ids: [CGWindowID]) async throws {
    let baseline = ProcessSample()
    try await Task.sleep(for: .seconds(1))
    baseline.report("baseline")
    let begin = CACurrentMediaTime()
    let filters = try await SnapshotCapture.filters(for: ids)
    try Task.checkCancellation()
    streams = filters.map { _ in WindowStream() }
    let starts = zip(streams, filters).map { stream, filter in
      Task { try await stream.start(filter) }
    }
    let results = await collect(starts)
    for result in results { try result.get() }
    while streams.contains(where: { $0.frame.buffer == nil }) {
      if streams.contains(where: \.failed) { throw WindowStream.Failure.stopped }
      if CACurrentMediaTime() - begin > 3 { throw WindowStream.Failure.unavailable }
      try await Task.sleep(for: .milliseconds(5))
    }
    let bytes = streams.compactMap(\.frame.buffer).map { CVPixelBufferGetDataSize($0) }.reduce(0, +)
    print(
      String(
        format: "warmup_ms=%.2f buffers_MiB=%.2f",
        (CACurrentMediaTime() - begin) * 1000, Double(bytes) / 1_048_576))
    let idle = ProcessSample()
    let counts = streams.map(\.count)
    try await Task.sleep(for: .seconds(1.5))
    idle.report("stream_idle")
    print("idle_frames", zip(streams, counts).map { $0.count - $1 })
    active = ProcessSample()
  }

  private func collect(_ tasks: [Task<Void, Error>]) async -> [Result<Void, Error>] {
    var results: [Result<Void, Error>] = []
    for task in tasks { results.append(await task.result) }
    return results
  }

  func images() throws -> [CGImage] {
    let begin = CACurrentMediaTime()
    let images = try streams.map { try $0.image() }
    let elapsed = CACurrentMediaTime() - begin
    let ages = streams.map { String(format: "%.1f", (begin - $0.frame.time) * 1000) }
    print(
      String(format: "conversion_ms=%.2f", elapsed * 1000), "age_ms", ages.joined(separator: ","))
    print("frames", streams.map(\.count))
    return images
  }

  func stop() async {
    active?.report("transitions")
    for stream in streams { await stream.stop() }
    streams.removeAll()
  }
}
