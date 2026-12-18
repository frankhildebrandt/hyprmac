import Foundation
import Pattern
import VTSession

package struct Sample: Codable {
  let device: String
  let frame: String
  package let child: pid_t
  package let client: pid_t
  package let connect: UInt64
  package let attached: UInt64
  package let readback: UInt64
  package let warm: UInt64
}

package struct Trial: CustomStringConvertible {
  let boundary: Boundary
  package let start: UInt64
  package let sample: Sample

  package var description: String {
    func ms(_ ns: UInt64) -> String { String(format: "%.3f", Double(ns) / 1e6) }
    return """
      \(boundary.rawValue) child=\(sample.child) client=\(sample.client) \(sample.device) \(sample.frame)
      attach=\(ms(sample.attached - sample.connect)) ms \
      first=\(ms(sample.readback - sample.attached)) ms \
      launch-to-frame=\(ms(sample.readback - start)) ms warm=\(ms(sample.warm)) ms
      """
  }
}

package func runTrial(binary: URL, boundary: Boundary) throws -> Trial {
  let (trial, directory) = try transfer(binary: binary, boundary: boundary)
  guard !FileManager.default.fileExists(atPath: directory) else { throw Failure.invalid }
  return trial
}

private func transfer(binary: URL, boundary: Boundary) throws -> (Trial, String) {
  let server = binary.deletingLastPathComponent().appending(path: "PTYProbe")
  let session = try Session(binary: server)
  let pid = try interruptClient(in: session, binary: binary)
  let pattern = Pattern(pid: pid)
  try session.stepWhileDetached(boundary.key, expecting: pattern.after + boundary.prefix)
  let process = Process()
  let output = Pipe()
  process.executableURL = binary
  process.arguments = ["resume", session.path, String(pid), boundary.rawValue]
  process.standardOutput = output
  let start = DispatchTime.now().uptimeNanoseconds
  try process.run()
  process.waitUntilExit()
  guard process.terminationReason == .exit, process.terminationStatus == 0,
    let result = try output.fileHandleForReading.readToEnd()
  else { throw Failure.closed }
  let sample = try JSONDecoder().decode(Sample.self, from: result)
  guard sample.client == process.processIdentifier, sample.child == pid,
    session.wait() == 17, !FileManager.default.fileExists(atPath: session.path)
  else { throw Failure.invalid }
  let trial = Trial(boundary: boundary, start: start, sample: sample)
  return (trial, (session.path as NSString).deletingLastPathComponent)
}
