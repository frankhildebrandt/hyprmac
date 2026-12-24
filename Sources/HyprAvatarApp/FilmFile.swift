import AVFoundation
import HyprAvatarControl
import HyprIPC

/// Writes the pictures and the sound of a film into an MP4 file. The pictures are already compressed.
actor FilmFile {
  private let writer: AVAssetWriter
  private let video: AVAssetWriterInput.SampleBufferReceiver
  private let audio: AVAssetWriterInput.SampleBufferReceiver
  private let look: CMVideoFormatDescription
  private let tone: CMAudioFormatDescription
  private let fps: Int
  /// The writer puts sound and pictures side by side and lets each one wait for the other, so the sound goes its
  /// own way into the file.
  private var speaking: Task<Void, any Error>?

  /// The setup comes with the first compressed picture.
  init(_ file: URL, _ format: FilmFormat, setup: Data, soundRate: Int) throws {
    writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
    writer.shouldOptimizeForNetworkUse = true
    look = try Self.look(format, setup)
    tone = try Self.tone(soundRate)
    video = Self.receiver(
      AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: look), in: writer
    )
    audio = Self.receiver(
      AVAssetWriterInput(mediaType: .audio, outputSettings: Self.audio, sourceFormatHint: tone),
      in: writer)
    fps = format.fps
    try writer.start()
    writer.startSession(atSourceTime: .zero)
  }

  private static var audio: [String: Any] {
    [
      AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: 128_000,
    ]
  }

  private static func receiver(_ input: AVAssetWriterInput, in writer: AVAssetWriter)
    -> AVAssetWriterInput.SampleBufferReceiver
  {
    input.expectsMediaDataInRealTime = false
    return writer.inputReceiver(for: input)
  }

  /// Players show the colours of a screen with these usual values.
  private static func look(_ format: FilmFormat, _ setup: Data) throws -> CMVideoFormatDescription {
    let extensions: [CFString: CFPropertyList] = [
      kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms: ["avcC": setup]
        as CFDictionary,
      kCMFormatDescriptionExtension_ColorPrimaries:
        kCMFormatDescriptionColorPrimaries_ITU_R_709_2,
      kCMFormatDescriptionExtension_TransferFunction:
        kCMFormatDescriptionTransferFunction_ITU_R_709_2,
      kCMFormatDescriptionExtension_YCbCrMatrix: kCMFormatDescriptionYCbCrMatrix_ITU_R_709_2,
    ]
    return try CMVideoFormatDescription(
      videoCodecType: .h264, width: format.width, height: format.height,
      extensions: .init(base: extensions))
  }

  private static func tone(_ rate: Int) throws -> CMAudioFormatDescription {
    try CMAudioFormatDescription(
      audioStreamBasicDescription: AudioStreamBasicDescription(
        mSampleRate: Double(rate), mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
        mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1,
        mBitsPerChannel: 16, mReserved: 0))
  }

  /// Begin to write the sound of so many pictures.
  func begin(_ sound: Soundtrack, pictures: Int) {
    let end = pictures * sound.rate / fps
    speaking = Task {
      for start in stride(from: 0, to: end, by: sound.rate) {
        try await append(sample(sound, start..<min(start + sound.rate, end)))
      }
      audio.finish()
    }
  }

  /// Wait for a place in the file. The receiver could wait by itself, but it does not notice that its task is cancelled
  /// and ends the whole app if the writer stops meanwhile.
  private func append(_ sound: CMReadySampleBuffer<CMReadOnlyDataBlockBuffer>) async throws {
    try Task.checkCancellation()
    while try !audio.appendImmediately(.init(sound)) {
      guard writer.status == .writing else { throw incomplete }
      try await Task.sleep(for: .milliseconds(10))
      try Task.checkCancellation()
    }
  }

  func add(_ pictures: [FilmPicture]) async throws {
    for picture in pictures { try await video.append(.init(sample(picture))) }
  }

  private func sample(_ sound: Soundtrack, _ range: Range<Int>)
    -> CMReadySampleBuffer<CMReadOnlyDataBlockBuffer>
  {
    CMReadySampleBuffer(
      audioDataBuffer: CMReadOnlyDataBlockBuffer(sound.samples(range)), formatDescription: tone,
      sampleCount: range.count,
      presentationTimeStamp: CMTime(
        value: CMTimeValue(range.lowerBound), timescale: CMTimeScale(sound.rate)))
  }

  /// Without the mark for pictures that need the ones before, a player could not jump into the film. It has to follow
  /// the initializer, which would lose it.
  private func sample(_ picture: FilmPicture) -> CMReadySampleBuffer<CMReadOnlyDataBlockBuffer> {
    let start = CMTime(value: CMTimeValue(picture.index), timescale: CMTimeScale(fps))
    let timing = CMSampleTimingInfo(
      duration: CMTime(value: 1, timescale: CMTimeScale(fps)), presentationTimeStamp: start,
      decodeTimeStamp: start)
    var sample = CMReadySampleBuffer(
      dataBuffer: CMReadOnlyDataBlockBuffer(picture.data), formatDescription: look,
      sampleProperties: [.init(size: picture.data.count, timing: timing)])
    sample.sampleProperties[0].attachments.isNotSync = !picture.isKey
    return sample
  }

  func finish() async throws {
    video.finish()
    try await speaking?.value
    await writer.finishWriting()
    if writer.status != .completed { throw incomplete }
  }

  private var incomplete: any Error { writer.error ?? CommandError("The film is incomplete") }

  /// The file disappears.
  func cancel() {
    speaking?.cancel()
    writer.cancelWriting()
  }
}
