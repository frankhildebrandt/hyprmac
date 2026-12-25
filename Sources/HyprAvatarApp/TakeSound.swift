import AVFoundation
import HyprAvatarControl
import HyprIPC

/// The sound of a recording and what the person says in it.
struct TakeSound: Sendable {
  private static let file = "take.wav"
  private static let words = "take.json"
  private static let rate = 48_000

  /// Missing if the movie has none.
  let sound: Recording?
  let transcript: Transcript

  /// Read what an import has left in the folder of a figure.
  init(in folder: URL) throws {
    transcript = try JSONDecoder().decode(
      Transcript.self, from: Data(contentsOf: folder.appending(path: Self.words)))
    let file = folder.appending(path: Self.file)
    sound =
      FileManager.default.fileExists(atPath: file.path)
      ? try Recording(wav: Data(contentsOf: file, options: .mappedIfSafe)) : nil
  }

  /// Copy the sound of a movie into the folder and write down its words.
  static func fill(
    _ folder: URL, from movie: URL, language: String, hear: TakeTools.Listener
  ) async throws {
    let asset = AVURLAsset(url: movie)
    let seconds = try await asset.load(.duration).seconds
    let sound = try await samples(of: asset, seconds: seconds)
    var words: [Transcript.Word] = []
    if let sound {
      let file = folder.appending(path: Self.file)
      try sound.wav.write(to: file)
      words = try await understood(file, language, hear)
    }
    let transcript = Transcript(language: language, seconds: seconds, words: words)
    try JSONEncoder().encode(transcript).write(to: folder.appending(path: Self.words))
  }

  /// The figure is worth having without its words too.
  private static func understood(_ file: URL, _ language: String, _ hear: TakeTools.Listener)
    async throws -> [Transcript.Word]
  {
    do { return joined(try await hear(file, language).flatMap(\.written)) } catch {
      try Task.checkCancellation()
      NSLog("%@", error.localizedDescription)
      return []
    }
  }

  /// Punctuation on its own belongs to the word before it.
  private static func joined(_ words: [Transcript.Word]) -> [Transcript.Word] {
    words.reduce(into: []) { words, word in
      if let last = words.last, !word.text.contains(where: { $0.isLetter || $0.isNumber }) {
        words[words.count - 1] = Transcript.Word(
          last.text + word.text, from: last.start, to: last.end)
      } else {
        words.append(word)
      }
    }
  }

  /// Every sample keeps its time in the movie, also if the sound begins late or has gaps.
  private static func samples(of asset: AVURLAsset, seconds: Double) async throws -> Recording? {
    let tracks = try await asset.loadTracks(withMediaType: .audio)
    guard !tracks.isEmpty else { return nil }
    let output = AVAssetReaderAudioMixOutput(
      audioTracks: tracks,
      audioSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ])
    let reader = try AVAssetReader(asset: asset)
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? CocoaError(.fileReadCorruptFile) }
    var samples = Data(count: 2 * Int((seconds * Double(rate)).rounded()))
    while let buffer = output.copyNextSampleBuffer() {
      try Task.checkCancellation()
      guard let data = try buffer.dataBuffer?.dataBytes() else { continue }
      let start = 2 * Int((buffer.presentationTimeStamp.seconds * Double(rate)).rounded())
      let shared = (start..<start + data.count).clamped(to: 0..<samples.count)
      guard !shared.isEmpty else { continue }
      samples.replaceSubrange(
        shared, with: data[shared.lowerBound - start..<shared.upperBound - start])
    }
    guard reader.status == .completed else {
      throw reader.error ?? CocoaError(.fileReadCorruptFile)
    }
    return Recording(samples: samples, rate: rate)
  }
}

extension TakeSound {
  /// Every sentence with its times, rounded because nobody needs more.
  func message(of addon: String) -> Message {
    func rounded(_ seconds: Double) -> Double { (seconds * 100).rounded() / 100 }
    var message: Message = [
      "addon": addon, "language": transcript.language, "seconds": rounded(transcript.seconds),
      "sentences": transcript.sentences.compactMap { sentence -> Message? in
        guard let first = sentence.first, let last = sentence.last else { return nil }
        return [
          "start": rounded(first.start), "end": rounded(last.end),
          "text": sentence.map(\.text).joined(separator: " "),
        ]
      },
    ]
    message["note"] = note
    return message
  }

  /// Why there are no words.
  private var note: String? {
    if sound == nil { return "The movie has no sound." }
    guard transcript.words.isEmpty else { return nil }
    return
      "macOS heard no words in \(transcript.language). If its speech model is missing, load the language in HyprVoice. Then import the movie again, with language if this one is wrong."
  }
}

extension HeardWord {
  /// The listener returns blanks, and sometimes several words at once. They share the time.
  fileprivate var written: [Transcript.Word] {
    let words = text.split(whereSeparator: \.isWhitespace)
    let length = (span.end - span.start) / Double(max(1, words.count))
    return words.enumerated().map { index, word in
      let start = span.start + Double(index) * length
      return Transcript.Word(String(word), from: start, to: start + max(0.01, length))
    }
  }
}
