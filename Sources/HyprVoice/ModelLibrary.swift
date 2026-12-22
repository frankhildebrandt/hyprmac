import Foundation

package struct ModelLibrary: Sendable {
  let storage: SpeechStorage
  let engine: URL
  let pack: @Sendable (VoiceChoice) -> SpeechPack?

  package init(
    storage: SpeechStorage = .init(),
    engine: URL = Bundle.main.bundleURL.appending(path: "Contents/Helpers/hyprvoice-asr"),
    pack: @escaping @Sendable (VoiceChoice) -> SpeechPack? = { $0.pack }
  ) {
    self.storage = storage
    self.engine = engine
    self.pack = pack
  }

  var available: Bool { FileManager.default.isExecutableFile(atPath: engine.path) }
}

extension LocalModels {
  /// An explicit app selection always means the bundled engine. Keep configured
  /// command lines for Lua profiles that supply their own model paths.
  func managed(_ model: VoiceModel) -> SpeechPack? {
    if let choice, choice.engine == model { return library.pack(choice) }
    switch model {
    case .whisper where whisperModel == nil: return library.pack(whisperSize)
    case .parakeet where parakeetModel == nil: return library.pack(.parakeet)
    default: return nil
    }
  }
}
