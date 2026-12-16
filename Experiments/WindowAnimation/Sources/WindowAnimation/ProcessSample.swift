import QuartzCore

/// Per-process counters exclude the WindowServer and the captured apps.
struct ProcessSample {
  private let start = CACurrentMediaTime()
  private let cpu = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
  private let gpu = readTaskInfo(TASK_POWER_INFO_V2, task_power_info_v2())?.gpu_energy
    .task_gpu_utilisation

  func report(_ label: String) {
    let end = ProcessSample()
    let seconds = end.start - start
    let percent = Double(end.cpu - cpu) / 1e9 / seconds * 100
    let memory = Self.readTaskInfo(TASK_VM_INFO, task_vm_info_data_t())?.phys_footprint
    let mib = memory.map { String(format: "%.1f", Double($0) / 1_048_576) } ?? "n/a"
    var gpuDelta = "n/a"
    if let gpu, let last = end.gpu, last >= gpu { gpuDelta = String(last - gpu) }
    print(
      label, String(format: "seconds=%.2f cpu_pct=%.2f", seconds, percent),
      "footprint_MiB=\(mib) gpu_counter_delta=\(gpuDelta)")
  }

  private static func readTaskInfo<T>(_ flavor: Int32, _ initial: T) -> T? {
    var value = initial
    var count = mach_msg_type_number_t(MemoryLayout<T>.size / MemoryLayout<integer_t>.size)
    let status = withUnsafeMutablePointer(to: &value) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(flavor), $0, &count)
      }
    }
    return status == KERN_SUCCESS ? value : nil
  }
}
