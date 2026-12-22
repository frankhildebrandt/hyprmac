import CoreAudio
import Darwin

/// Core Audio can temporarily attenuate other playback even on fixed-level USB outputs.
/// Resolve the private function at runtime so the normal volume control remains available.
@MainActor package enum OutputDamping {
  private typealias Duck =
    @convention(c) (
      AudioDeviceID, Float32, UnsafePointer<AudioTimeStamp>?, Float32
    ) -> OSStatus
  private static let duck: Duck? = {
    guard
      let library = dlopen(
        "/System/Library/Frameworks/CoreAudio.framework/CoreAudio", RTLD_LAZY | RTLD_LOCAL),
      let function = dlsym(library, "AudioDeviceDuck")
    else { return nil }
    return unsafeBitCast(function, to: Duck.self)
  }()

  static func begin(_ fraction: Float) -> (@MainActor () -> Void)? {
    guard let duck, let device = try? AudioHardwareSystem.shared.defaultOutputDevice else {
      return nil
    }
    return apply(to: device, fraction: fraction) { id, gain in
      duck(id, gain, nil, gain == 1 ? 0.1 : 0.08)
    }
  }

  package static func apply(
    to device: AudioHardwareDevice, fraction: Float,
    change: @escaping (AudioDeviceID, Float) -> OSStatus
  ) -> (@MainActor () -> Void)? {
    guard let uid = try? device.uid, !uid.isEmpty,
      change(device.id, fraction) == noErr
    else { return nil }
    return {
      guard (try? device.uid) == uid else { return }
      _ = change(device.id, 1)
    }
  }
}
