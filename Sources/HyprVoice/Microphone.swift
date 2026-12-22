import AVFoundation

package enum CaptureFormat {
  package static func accepts(_ format: AudioStreamBasicDescription, model: VoiceModel = .apple)
    -> Bool
  {
    format.mFormatID == kAudioFormatLinearPCM && format.mChannelsPerFrame == 1
      && format.mSampleRate == Double(model.sampleRate)
      && format.mBitsPerChannel == 16 && format.mBytesPerFrame == 2
      && format.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0
      && format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0
  }

  package static func forward(
    _ buffer: CMSampleBuffer, model: VoiceModel = .apple,
    to feed: AsyncThrowingStream<Data, any Error>.Continuation
  ) throws {
    guard let bytes = try extract(buffer, model: model) else { return }
    if case .dropped = feed.yield(bytes) { throw VoiceFailure.invalidAudio }
  }

  /// Core Media may deliver timing markers without samples at either end of a capture.
  private static func extract(_ buffer: CMSampleBuffer, model: VoiceModel) throws -> Data? {
    if buffer.numSamples == 0 { return nil }
    guard let description = buffer.formatDescription,
      let format = CMAudioFormatDescriptionGetStreamBasicDescription(description),
      accepts(format.pointee, model: model), let audio = buffer.dataBuffer,
      audio.dataLength == buffer.numSamples * 2, audio.dataLength > 0
    else {
      throw VoiceFailure.invalidAudio
    }
    var data = Data(count: audio.dataLength)
    let status = data.withUnsafeMutableBytes { bytes in
      CMBlockBufferCopyDataBytes(
        audio, atOffset: 0, dataLength: bytes.count,
        destination: bytes.baseAddress!)
    }
    guard status == noErr else { throw VoiceFailure.invalidAudio }
    return data
  }
}

/// One serial queue owns the device, its callbacks, and all session changes.
final class Microphone: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable
{
  private let queue = DispatchQueue(label: "HyprVoice.microphone", qos: .userInitiated)
  private let model: VoiceModel
  private var session: AVCaptureSession?
  private var observers = [NSObjectProtocol]()
  private let channel = AsyncThrowingStream<Data, any Error>.makeStream(
    bufferingPolicy: .bufferingOldest(256))

  init(model: VoiceModel) { self.model = model }

  func start() -> AsyncThrowingStream<Data, any Error> {
    queue.async {
      do { try self.capture() } catch { self.end(.microphone) }
    }
    return channel.stream
  }

  func stop() { queue.async { self.end(nil) } }

  private func capture() throws {
    guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
      let device = AVCaptureDevice.default(for: .audio)
    else { throw VoiceFailure.microphone }
    let input = try AVCaptureDeviceInput(device: device)
    let output = AVCaptureAudioDataOutput()
    let session = AVCaptureSession()
    guard session.canAddInput(input) else { throw VoiceFailure.microphone }
    session.addInput(input)
    guard session.canAddOutput(output) else { throw VoiceFailure.microphone }
    session.addOutput(output)
    output.audioSettings = [
      AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: model.sampleRate,
      AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    output.setSampleBufferDelegate(self, queue: queue)
    self.session = session
    observers = [
      AVCaptureSession.runtimeErrorNotification, AVCaptureSession.wasInterruptedNotification,
    ]
    .map { name in
      NotificationCenter.default.addObserver(forName: name, object: session, queue: nil) {
        [weak self] _ in
        guard let self else { return }
        self.queue.async { self.end(.microphone) }
      }
    }
    session.startRunning()
    if !session.isRunning { end(.microphone) }
  }

  private func end(_ error: VoiceFailure?) {
    dispatchPrecondition(condition: .onQueue(queue))
    for token in observers { NotificationCenter.default.removeObserver(token) }
    observers.removeAll()
    session?.stopRunning()
    session = nil
    channel.continuation.finish(throwing: error)
  }

  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard session != nil else { return }
    do {
      try CaptureFormat.forward(sampleBuffer, model: model, to: channel.continuation)
    } catch {
      channel.continuation.finish(throwing: VoiceFailure.invalidAudio)
      stop()
    }
  }
}
