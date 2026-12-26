import Foundation
import HyprAvatarControl
import HyprIPC
import Testing
import VideoToolbox

@testable import HyprAvatarApp

/// Plays the part of BetterCam: it asks for pictures and reads what the stage sends.
final class FakeCameraReader: Sendable {
  struct Packet { let kind: UInt8, data: Data, time: TimeInterval }
  /// Short, because the path of a socket must not be long.
  let folder = URL(filePath: "/tmp/out-\(UUID().uuidString.prefix(8))")
  /// Nil when a connection ends.
  let packets: AsyncStream<Packet?>
  private let descriptor: Int32

  init(pace: UInt8, limit: Int = .max) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    let (packets, continuation) = AsyncStream<Packet?>.makeStream()
    self.packets = packets
    let descriptor = try LocalSocket.open(
      folder.appending(path: "output.sock").path, listening: true)
    self.descriptor = descriptor
    listen(descriptor, 4)
    Thread.detachNewThread {
      while case let stage = accept(descriptor, nil, nil), stage >= 0 {
        LocalSocket.configure(stage)
        _ = withUnsafeBytes(of: pace) { write(stage, $0.baseAddress, 1) }
        for _ in 0..<limit {
          guard let head = Self.read(5, from: stage),
            let data = Self.read(head.prefix(4).reduce(0) { $0 << 8 | Int($1) }, from: stage)
          else { break }
          continuation.yield(
            Packet(kind: head[4], data: data, time: ProcessInfo.processInfo.systemUptime))
        }
        close(stage)
        continuation.yield(nil)
      }
    }
  }

  private static func read(_ count: Int, from stage: Int32) -> Data? {
    var data = Data(count: count)
    let isComplete = data.withUnsafeMutableBytes { bytes in
      var offset = 0
      while offset < count {
        let part = Darwin.read(stage, bytes.baseAddress! + offset, count - offset)
        guard part > 0 else { return false }
        offset += part
      }
      return true
    }
    return isComplete ? data : nil
  }

  func stop() {
    shutdown(descriptor, SHUT_RDWR)
    close(descriptor)
    try? FileManager.default.removeItem(at: folder)
  }
}

@MainActor private func stage(for reader: FakeCameraReader) async throws -> StageView {
  let stage = StageView(files: URL(filePath: try #require(stageFiles)), betterCam: reader.folder)
  stage.show(try StageState(light: "studio", camera: .auto, lights: LightTable()))
  try await stage.waitUntilReady()
  return stage
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)), arguments: [30, 60])
func aStageThatNobodySeesKeepsThePaceOfTheCamera(pace: UInt8) async throws {
  let reader = try FakeCameraReader(pace: pace)
  defer { reader.stop() }
  let stage = try await stage(for: reader)
  var packets: [FakeCameraReader.Packet] = []
  for await packet in reader.packets {
    packets.append(try #require(packet))
    if packets.count == 1 + 5 * Int(pace) || packets[0].time < packet!.time - 20 { break }
  }
  #expect(stage.output.phase == .running)
  #expect(packets.prefix(2).map(\.kind) == [2, 1])
  #expect(packets.dropFirst(2).allSatisfy { $0.kind == 0 })
  // The first pictures still build the stage.
  let times = packets.dropFirst(1 + 2 * Int(pace)).map(\.time)
  let gaps = zip(times.dropFirst(), times).map(-)
  let measured = Double(gaps.count) / gaps.reduce(0, +)
  #expect(measured > 0.9 * Double(pace))
}

@MainActor @Test(.enabled(if: stageFiles != nil), .timeLimit(.minutes(1)))
func theStageComesBackToANewReaderAndEndsWithItsWindow() async throws {
  let reader = try FakeCameraReader(pace: 30, limit: 3)
  defer { reader.stop() }
  let stage = try await stage(for: reader)
  var kinds: [UInt8?] = []
  for await packet in reader.packets {
    kinds.append(packet?.kind)
    if kinds.count == 8 { break }
  }
  #expect(kinds == [2, 1, 0, nil, 2, 1, 0, nil])
  stage.isOpen = false
  #expect(stage.output.phase == nil)
}
