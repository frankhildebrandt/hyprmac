import AudioToolbox
import CoreAudio
import Foundation
import HyprVoice
import Observation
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

@Test @MainActor
func temporaryDampingWorksWithoutADeviceVolumeControlAndReleasesOnTheSameOutput() throws {
  let voice = runtime()
  let usb = FakeHardware(id: 731)
  usb.writable = false
  let other = FakeHardware(id: 742)
  var current = usb
  var devices: [AudioDeviceID] = []
  var levels: [Float] = []
  voice.playback.output = {
    Issue.record("The volume slider must stay untouched")
    return nil
  }
  voice.playback.dampen = { fraction in
    OutputDamping.apply(to: current, fraction: fraction) { id, gain in
      devices.append(id)
      levels.append(gain)
      return noErr
    }
  }
  try voice.hold(.start)
  #expect(devices == [731])
  #expect(levels == [0.4])
  current = other
  try voice.hold(.stop)
  try voice.execute(.cancel)
  #expect(devices == [731, 731])
  #expect(levels == [0.4, 1])
  #expect(usb.writes.isEmpty)
  #expect(other.writes.isEmpty)
}

@Test(.timeLimit(.minutes(1))) @MainActor
func hiddenPlayerIdentityUsesTheConfiguredDampingEvenOnUSB() async throws {
  let voice = runtime()
  let usb = FakeHardware(id: 549)
  usb.writable = false
  let probe = DampingLog()
  voice.settings = try config(
    "option('playback','pause') app('private.app',{playback_volume=0.25})")
  voice.playback.transport = MediaTransport(
    pid: { $0(0) }, state: { _ in Issue.record("No player to inspect") },
    send: { _ in
      Issue.record("No player to pause")
      return false
    })
  voice.playback.dampen = { fraction in
    OutputDamping.apply(to: usb, fraction: fraction) { _, value in
      probe.writes.append(value)
      return noErr
    }
  }
  try voice.hold(.start)
  try await waitForVoice { probe.writes == [0.25] }
  usb.identity = "new device with reused ID"
  try voice.hold(.cancel)
  #expect(probe.writes == [0.25])
  #expect(usb.writes.isEmpty)
}

@MainActor @Observable private final class DampingLog {
  var writes = [Float]()
}

@Test @MainActor func aRejectedDuckUsesTheAvailableHardwareSliderExactlyOnce() throws {
  let voice = runtime()
  let speakers = FakeHardware(id: 47)
  var requests: [Float] = []
  voice.playback.dampen = { fraction in
    OutputDamping.apply(to: speakers, fraction: fraction) { _, value in
      requests.append(value)
      return kAudioHardwareUnsupportedOperationError
    }
  }
  voice.playback.output = { SystemOutput(speakers) }
  try voice.hold(.start)
  try voice.hold(.stop)
  try voice.execute(.cancel)
  #expect(requests == [0.4])
  #expect(speakers.writes == [0.3, 0.75])
}
