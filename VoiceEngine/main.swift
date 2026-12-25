import Foundation

/// A private, one-shot worker. The parent supplies verified local model paths,
/// enforces the deadline and owns the temporary audio and result directory.
enum Failure: Error { case arguments, audio, configuration, decoding }

private func recognizer() throws -> OpaquePointer {
  let args = CommandLine.arguments
  let argv = CommandLine.unsafeArgv
  let cpu = strdup("cpu")
  let task = strdup("transcribe")
  let method = strdup("greedy_search")
  defer {
    free(cpu)
    free(task)
    free(method)
  }

  var config = SherpaOnnxOfflineRecognizerConfig()
  config.model_config.num_threads = 4
  config.model_config.provider = UnsafePointer(cpu)
  config.decoding_method = UnsafePointer(method)
  if args.count == 8 && args[1] == "whisper" {
    config.model_config.whisper.encoder = UnsafePointer(argv[5])
    config.model_config.whisper.decoder = UnsafePointer(argv[6])
    config.model_config.whisper.language = UnsafePointer(argv[2])
    config.model_config.whisper.task = UnsafePointer(task)
    config.model_config.tokens = UnsafePointer(argv[7])
  } else if args.count == 9 && args[1] == "parakeet" {
    config.model_config.transducer.encoder = UnsafePointer(argv[5])
    config.model_config.transducer.decoder = UnsafePointer(argv[6])
    config.model_config.transducer.joiner = UnsafePointer(argv[7])
    config.model_config.tokens = UnsafePointer(argv[8])
  } else {
    throw Failure.arguments
  }
  guard let model = SherpaOnnxCreateOfflineRecognizer(&config) else { throw Failure.configuration }
  return model
}

private func recognize(_ model: OpaquePointer, _ audio: UnsafeBufferPointer<Float>) throws -> String
{
  guard let stream = SherpaOnnxCreateOfflineStream(model) else { throw Failure.decoding }
  defer { SherpaOnnxDestroyOfflineStream(stream) }
  SherpaOnnxAcceptWaveformOffline(stream, 16_000, audio.baseAddress, Int32(audio.count))
  SherpaOnnxDecodeOfflineStream(model, stream)
  guard let result = SherpaOnnxGetOfflineStreamResult(stream) else { throw Failure.decoding }
  defer { SherpaOnnxDestroyOfflineRecognizerResult(result) }
  guard let text = result.pointee.text, let value = String(validatingCString: text) else {
    throw Failure.decoding
  }
  return value.trimmingCharacters(in: .whitespacesAndNewlines)
}

private func transcribe() throws {
  let args = CommandLine.arguments
  guard args.count == 8 || args.count == 9,
    let buffer = SherpaOnnxReadWave(args[3])
  else { throw Failure.audio }
  defer { SherpaOnnxFreeWave(buffer) }
  let wave = buffer.pointee
  guard wave.sample_rate == 16_000, wave.num_samples > 0, wave.num_samples <= 16_000 * 300,
    let samples = wave.samples
  else { throw Failure.audio }
  let audio = UnsafeBufferPointer(start: samples, count: Int(wave.num_samples))
  let model = try recognizer()
  defer { SherpaOnnxDestroyOfflineRecognizer(model) }
  let words = try OfflineAudio.sections(audio).map {
    try recognize(model, UnsafeBufferPointer(rebasing: audio[$0]))
  }
  let text = words.filter { !$0.isEmpty }.joined(separator: " ")
  try Data(text.utf8).write(to: URL(fileURLWithPath: args[4]), options: .withoutOverwriting)
}

do {
  let args = CommandLine.arguments
  if args.dropFirst().first == "listen" {
    try ActivationWord.listen(args.dropFirst(2))
  } else {
    try transcribe()
  }
} catch { exit(1) }
