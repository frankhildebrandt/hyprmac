import AudioToolbox
import CoreAudio
import Foundation
import HyprVoice
import Testing

/// No calls escape this synthetic device, including the default-output lookup.
private final class FakeHardware: AudioHardwareDevice, @unchecked Sendable {
  var scalar: Float = 0.75
  var writable = true
  var identity = "speakers"
  var writes: [Float] = []
  override var uid: String { identity }

  override func isPropertySettable(address: AudioObjectPropertyAddress) throws -> Bool {
    try verify(address)
    return writable
  }

  override func propertyData(address: AudioObjectPropertyAddress, qualifier: Data?) throws -> Data {
    try verify(address)
    return withUnsafeBytes(of: scalar) { Data($0) }
  }

  override func setPropertyData(
    address: AudioObjectPropertyAddress, qualifier: Data?, data: Data
  ) throws {
    try verify(address)
    try #require(data.count == MemoryLayout<Float>.size)
    scalar = data.withUnsafeBytes { $0.loadUnaligned(as: Float.self) }
    writes.append(scalar)
  }

  private func verify(_ address: AudioObjectPropertyAddress) throws {
    try #require(address.mSelector == kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
    try #require(address.mScope == kAudioDevicePropertyScopeOutput)
    try #require(address.mElement == kAudioObjectPropertyElementMain)
  }
}

@Test @MainActor func theAudioAdapterOnlyChangesTheVirtualMainOutputVolume() throws {
  let voice = runtime()
  let hardware = FakeHardware(id: kAudioObjectUnknown)
  voice.playback.output = { SystemOutput(hardware) }
  try voice.hold(.start)
  #expect(hardware.writes == [0.3])
  try voice.hold(.cancel)
  #expect(hardware.writes == [0.3, 0.75])
}

@Test @MainActor func theAdapterNeverWritesToAFixedOrReassignedDevice() throws {
  let hardware = FakeHardware(id: kAudioObjectUnknown)
  hardware.writable = false
  #expect(SystemOutput(hardware) == nil)
  hardware.writable = true
  let voice = runtime()
  voice.playback.output = { SystemOutput(hardware) }
  try voice.execute(.start)
  hardware.identity = "replacement"
  try voice.execute(.cancel)
  #expect(hardware.writes == [0.3])
}
