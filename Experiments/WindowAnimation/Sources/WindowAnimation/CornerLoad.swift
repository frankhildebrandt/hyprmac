import IOKit
import QuartzCore

/// IOAccelerator reports the entire device, including unrelated desktop activity.
@MainActor
enum CornerLoad {
  static func measure(_ label: String, samples: Int = 10) async throws {
    let service = IOServiceGetMatchingService(
      kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    defer { if service != 0 { IOObjectRelease(service) } }
    let process = ProcessSample()
    var values: [Double] = []
    for _ in 0..<samples {
      try await Task.sleep(for: .milliseconds(200))
      if service != 0,
        let stats = IORegistryEntryCreateCFProperty(
          service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() as? [String: Any],
        let usage = stats["Device Utilization %"] as? Double
      {
        values.append(usage)
      }
    }
    process.report(label)
    if !values.isEmpty {
      print(String(format: "device_gpu_pct=%.1f", values.reduce(0, +) / Double(values.count)))
    } else {
      print("device_gpu_pct=n/a")
    }
  }
}
