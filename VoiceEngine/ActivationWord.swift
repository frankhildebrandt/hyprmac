import Foundation

/// Reads 16 kHz PCM16 from standard input and ends with status 0 once it hears the phrase.
/// The sound stays in this process and nothing is stored.
enum ActivationWord {
  /// German speakers say both parts in several ways. All of them passed the same measurements.
  private static let phrase: String = {
    let vowels = ["AH0", "AO1", "AA0"]
    let glides = ["Y UW1", "UW1"]
    let endings = ["ER0", "AH0"]
    var lines: [String] = []
    for hey in ["HH EY1", "HH AY1"] {
      for vowel in vowels {
        for glide in glides {
          for ending in endings { lines.append("\(hey) K \(vowel) M P \(glide) T \(ending)") }
        }
      }
    }
    return lines.map { $0 + " @HEY_COMPUTER\n" }.joined()
  }()

  static func listen(_ files: ArraySlice<String>) throws {
    guard files.count == 4 else { throw Failure.arguments }
    let paths = files.map { strdup($0) } + [strdup("cpu"), strdup(phrase)]
    defer { for path in paths { free(path) } }
    var config = SherpaOnnxKeywordSpotterConfig()
    config.feat_config.sample_rate = 16_000
    config.feat_config.feature_dim = 80
    config.model_config.transducer.encoder = UnsafePointer(paths[0])
    config.model_config.transducer.decoder = UnsafePointer(paths[1])
    config.model_config.transducer.joiner = UnsafePointer(paths[2])
    config.model_config.tokens = UnsafePointer(paths[3])
    config.model_config.provider = UnsafePointer(paths[4])
    config.model_config.num_threads = 1
    config.max_active_paths = 4
    config.num_trailing_blanks = 1
    config.keywords_score = 2
    config.keywords_threshold = 0.15
    config.keywords_buf = UnsafePointer(paths[5])
    config.keywords_buf_size = Int32(phrase.utf8.count)
    guard let spotter = SherpaOnnxCreateKeywordSpotter(&config) else { throw Failure.configuration }
    defer { SherpaOnnxDestroyKeywordSpotter(spotter) }
    guard let stream = SherpaOnnxCreateKeywordStream(spotter) else { throw Failure.decoding }
    defer { SherpaOnnxDestroyOnlineStream(stream) }
    while let samples = try read() {
      SherpaOnnxOnlineStreamAcceptWaveform(stream, 16_000, samples, Int32(samples.count))
      if heard(spotter, stream) { return }
    }
    throw Failure.audio
  }

  /// A pipe can split a sample, so read until a tenth of a second is complete.
  private static func read() throws -> [Float]? {
    var bytes = Data()
    while bytes.count < 3200 {
      guard let next = try FileHandle.standardInput.read(upToCount: 3200 - bytes.count),
        !next.isEmpty
      else { return nil }
      bytes.append(next)
    }
    return bytes.withUnsafeBytes { buffer in
      buffer.bindMemory(to: Int16.self).map { Float($0) / 32768 }
    }
  }

  private static func heard(_ spotter: OpaquePointer, _ stream: OpaquePointer) -> Bool {
    while SherpaOnnxIsKeywordStreamReady(spotter, stream) != 0 {
      SherpaOnnxDecodeKeywordStream(spotter, stream)
      guard let result = SherpaOnnxGetKeywordResult(spotter, stream) else { continue }
      defer { SherpaOnnxDestroyKeywordResult(result) }
      if result.pointee.keyword.pointee != 0 { return true }
    }
    return false
  }
}
