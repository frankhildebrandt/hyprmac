import Testing

@testable import WindowAnimation

@Test(arguments: [60, 120])
func prewarmedStreamWaitsOneDisplayInterval(_ fps: Int) {
  let lead = LiveExperiment.Mode.stream.leadTime(maximumFPS: fps)
  #expect(lead == 1.0 / Double(fps))
}
