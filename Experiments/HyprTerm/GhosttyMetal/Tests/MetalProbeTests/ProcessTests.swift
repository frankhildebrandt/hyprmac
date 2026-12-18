import Foundation
import MetalProbe
import Pattern
import Testing

private final class Token {}

@Test(arguments: Boundary.allCases)
func newProcessReportsTransportAndVerifiedMetalReadback(_ boundary: Boundary) throws {
  let binary = Bundle(for: Token.self).bundleURL.deletingLastPathComponent()
    .appending(path: "MetalProbe")
  let trial = try runTrial(binary: binary, boundary: boundary)
  #expect(trial.sample.client != getpid())
  #expect(trial.sample.client != trial.sample.child)
  #expect(trial.start < trial.sample.connect)
  #expect(trial.sample.connect < trial.sample.attached)
  #expect(trial.sample.attached < trial.sample.readback)
  #expect(trial.sample.warm > 0)
}
