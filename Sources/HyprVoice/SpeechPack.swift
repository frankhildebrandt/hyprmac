import Foundation

/// Files come from pinned sherpa-onnx conversions. ONNX weights use their LFS SHA-256.
/// For the two plain token dictionaries the Hub publishes a Git blob identifier.
package struct SpeechPack: Sendable {
  package struct File: Sendable {
    package let name: String
    package let size: Int
    package let digest: String
    package let url: URL
  }

  package let revision: String
  package let files: [File]
  package var total: Int { files.reduce(0) { $0 + $1.size } }

  package init(_ repository: String, _ revision: String, _ entries: [(String, Int, String)]) {
    self.revision = revision
    let base = URL(string: "https://huggingface.co")!
      .appending(path: repository).appending(path: "resolve").appending(path: revision)
    files = entries.map {
      File(name: $0.0, size: $0.1, digest: $0.2, url: base.appending(component: $0.0))
    }
  }
}

extension VoiceChoice {
  package var pack: SpeechPack? {
    switch self {
    case .apple, .appleDictation, .openai, .openaiLive, .groqWhisper, .groqTurbo: nil
    case .whisperTiny:
      SpeechPack(
        "csukuangfj/sherpa-onnx-whisper-tiny", "65176e2deb88badc814a94058666cadccc29b61c",
        [
          (
            "tiny-encoder.int8.onnx", 12_937_772,
            "d24fb083ae3b1041fc24e97971d60e280c9342201fbb67b0ab428a8b4a51a434"
          ),
          (
            "tiny-decoder.int8.onnx", 89_855_401,
            "d2fece8dd42771f1df975c6c0445770d0c292bf7547c2cae04a6c0cc57540925"
          ),
          ("tiny-tokens.txt", 816730, "a4edf0b719c10d28cd83f8c294449f99ff5d5dc0"),
        ])
    case .whisperBase:
      SpeechPack(
        "csukuangfj/sherpa-onnx-whisper-base", "bb53ee204431c90d314c1cc08d28d23e5b7927cc",
        [
          (
            "base-encoder.int8.onnx", 29_120_534,
            "0b8fb1304b6109976038efff5ace81720e00386f3ff6b54ee8c75291ca0a1e11"
          ),
          (
            "base-decoder.int8.onnx", 130_672_026,
            "9759d217388a01b3a4c7c15533201067b48ae819c4daafc8624e64b9409dc02d"
          ),
          ("base-tokens.txt", 816730, "a4edf0b719c10d28cd83f8c294449f99ff5d5dc0"),
        ])
    case .whisperSmall:
      SpeechPack(
        "csukuangfj/sherpa-onnx-whisper-small", "8f3c18b358db4d1f2fc1eae49d75cd20989e4309",
        [
          (
            "small-encoder.int8.onnx", 112_442_483,
            "4cbe7b22fa9026b843b60a68640c747de05bafb1a11b57edc0e66c232d9f33a9"
          ),
          (
            "small-decoder.int8.onnx", 262_226_114,
            "acad50b5c782696e91b55914cc5ab4f756f1532f76e22aa6fc615f39fb69a8ee"
          ),
          ("small-tokens.txt", 816730, "a4edf0b719c10d28cd83f8c294449f99ff5d5dc0"),
        ])
    case .parakeet:
      SpeechPack(
        "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
        "47ae16ffe8296c615b38407145d645adf5f9e8c0",
        [
          (
            "encoder.int8.onnx", 653_312_901,
            "269c3819b33395c9a85b68afa6378d76cb52ccb2f38cb9e657285c23e0a1ebe8"
          ),
          (
            "decoder.int8.onnx", 11_845_274,
            "0222a86147299d4dee90edf95b6d13827edb42ad8b7c9cf0b2582f030937c0b5"
          ),
          (
            "joiner.int8.onnx", 6_355_277,
            "cbd02f3696e9944970111fb439d9c3fd365a80374565f13f2b9c7007d253fc98"
          ),
          ("tokens.txt", 93939, "fc43e1c723e262df60b70e1919614417162d1fe2"),
        ])
    }
  }
}
