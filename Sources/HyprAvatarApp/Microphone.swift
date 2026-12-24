import AVFoundation
import HyprAvatarControl

/// Turns what the microphone hears into mouth shapes, as long as somebody wants that. The sound is
/// neither kept nor sent anywhere.
@MainActor final class Microphone {
  enum Failure { case denied, missing }

  private let heard: ([String: Double]) -> Void
  private let failed: (Failure) -> Void
  private var capture: Capture?
  private var isWanted = false

  init(heard: @escaping ([String: Double]) -> Void, failed: @escaping (Failure) -> Void) {
    (self.heard, self.failed) = (heard, failed)
  }

  /// The first time macOS asks the user. Until the answer nothing is heard.
  func listen(_ isWanted: Bool) {
    guard isWanted != self.isWanted else { return }
    self.isWanted = isWanted
    guard isWanted else { return stop() }
    Task {
      let isAllowed = await AVCaptureDevice.requestAccess(for: .audio)
      guard self.isWanted, capture == nil else { return }
      if isAllowed { start() } else { fail(.denied) }
    }
  }

  private func start() {
    let (sounds, feed) = AsyncStream<[String: Double]>.makeStream(
      bufferingPolicy: .bufferingNewest(1))
    let capture = Capture(feed: feed)
    self.capture = capture
    capture.start()
    Task {
      for await visemes in sounds where self.capture === capture { heard(visemes) }
      if self.capture === capture { fail(.missing) }
    }
  }

  private func stop() {
    capture?.stop()
    capture = nil
    heard([:])
  }

  private func fail(_ failure: Failure) {
    isWanted = false
    stop()
    failed(failure)
  }
}

/// One serial queue owns the device and all changes of the session. The feed ends when the device is gone.
private final class Capture: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate,
  @unchecked Sendable
{
  private let queue = DispatchQueue(label: "HyprAvatar.microphone", qos: .userInitiated)
  private let feed: AsyncStream<[String: Double]>.Continuation
  private var session: AVCaptureSession?
  private var observers: [any NSObjectProtocol] = []
  private var reader = LipReader()
  private var last: [String: Double]?

  init(feed: AsyncStream<[String: Double]>.Continuation) { self.feed = feed }

  func start() { queue.async { self.open() } }
  func stop() { queue.async { self.close() } }

  private func open() {
    let session = AVCaptureSession()
    let output = AVCaptureAudioDataOutput()
    guard let device = AVCaptureDevice.default(for: .audio),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input),
      session.canAddOutput(output)
    else { return close() }
    session.addInput(input)
    session.addOutput(output)
    output.audioSettings = [
      AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: LipReader.rate,
      AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
      AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
    ]
    output.setSampleBufferDelegate(self, queue: queue)
    self.session = session
    observers = [
      (AVCaptureSession.runtimeErrorNotification, session),
      (AVCaptureDevice.wasDisconnectedNotification, device),
    ].map { (name: Notification.Name, source: AnyObject) in
      NotificationCenter.default.addObserver(forName: name, object: source, queue: nil) {
        [weak self] _ in self?.stop()
      }
    }
    session.startRunning()
    if !session.isRunning { close() }
  }

  private func close() {
    observers.forEach(NotificationCenter.default.removeObserver)
    observers = []
    session?.stopRunning()
    session = nil
    feed.finish()
  }

  /// Silence is told only once.
  func captureOutput(
    _ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard session != nil, let bytes = try? buffer.dataBuffer?.dataBytes() else { return }
    let sound = bytes.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    guard let visemes = reader.read(sound), visemes != last else { return }
    last = visemes
    feed.yield(visemes)
  }
}
