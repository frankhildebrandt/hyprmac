import AudioToolbox
import CoreAudio
import Foundation

@MainActor package final class SystemOutput: PlaybackOutput {
  private let device: AudioHardwareDevice
  private let uid: String
  private let address = AudioObjectPropertyAddress(
    mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
    mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)

  static func current() -> SystemOutput? {
    guard let device = try? AudioHardwareSystem.shared.defaultOutputDevice else { return nil }
    return SystemOutput(device)
  }

  package init?(_ device: AudioHardwareDevice) {
    guard let uid = try? device.uid, !uid.isEmpty,
      (try? device.isPropertySettable(address: address)) == true
    else { return nil }
    self.uid = uid
    self.device = device
  }

  package var volume: Float? {
    guard let data = try? device.propertyData(address: address),
      data.count == MemoryLayout<Float>.size
    else { return nil }
    return data.withUnsafeBytes { $0.loadUnaligned(as: Float.self) }
  }

  package func setVolume(_ value: Float) -> Bool {
    do {
      guard try device.uid == uid else { return false }
      let data = withUnsafeBytes(of: value) { Data($0) }
      try device.setPropertyData(address: address, data: data)
      return true
    } catch { return false }
  }
}
