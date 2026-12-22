import Foundation
import HyprIPC

package struct LocalModels: Sendable {
  var library = ModelLibrary()
  package internal(set) var whisperSize = VoiceChoice.whisperBase
  var choice: VoiceChoice?
  package var whisperBinary = "/opt/homebrew/bin/whisper-cli"
  package var whisperModel: String?
  package var parakeetBinary = NSHomeDirectory() + "/.local/bin/parakeet-mlx"
  package var parakeetModel: String?
  package var externalBinary: String?

  mutating func setPath(_ key: String, _ path: String) throws {
    guard path.hasPrefix("/") || path.hasPrefix("~/") else {
      throw CommandError("Expected an absolute local path")
    }
    let full = (path as NSString).expandingTildeInPath
    switch key {
    case "whisper_binary": whisperBinary = full
    case "whisper_model": whisperModel = full
    case "parakeet_binary": parakeetBinary = full
    case "parakeet_model": parakeetModel = full
    case "external_binary": externalBinary = full
    default: throw CommandError("Unknown local recognizer setting")
    }
  }
}

extension VoiceProfile {
  var languageCode: String { Self.languageCode(for: locale) }
  static func languageCode(for locale: String) -> String {
    String(locale.prefix(while: { $0 != "-" })).lowercased()
  }
}

extension LocalModels {
  func tool(for model: VoiceModel) throws -> String {
    if let pack = managed(model) {
      guard library.available && library.storage.installed(pack) else {
        throw VoiceFailure.missingModel
      }
      return library.engine.path
    }
    let path: String?
    switch model {
    case .external: path = externalBinary
    case .whisper:
      guard let whisperModel, readableFile(whisperModel) else { throw VoiceFailure.missingModel }
      path = whisperBinary
    case .parakeet:
      guard let parakeetModel, readableFile(parakeetModel + "/config.json"),
        readableFile(parakeetModel + "/model.safetensors")
      else { throw VoiceFailure.missingModel }
      path = parakeetBinary
    default: throw VoiceFailure.missingModel
    }
    guard let path, FileManager.default.isExecutableFile(atPath: path) else {
      throw VoiceFailure.missingModel
    }
    return path
  }

  private func readableFile(_ path: String) -> Bool {
    var directory = ObjCBool(false)
    return FileManager.default.fileExists(atPath: path, isDirectory: &directory)
      && !directory.boolValue && FileManager.default.isReadableFile(atPath: path)
  }

  func arguments(for profile: VoiceProfile, input: URL, result: URL) throws -> [String] {
    if let pack = managed(profile.model) {
      let folder = library.storage.folder(pack)
      return [profile.model.rawValue, profile.languageCode, input.path, result.path]
        + pack.files.map { folder.appending(component: $0.name).path }
    }
    switch profile.model {
    case .external:
      return [input.path, result.path, profile.locale]
    case .parakeet:
      guard let parakeetModel else { throw VoiceFailure.missingModel }
      return [
        "--model", parakeetModel, "--output-dir", result.deletingLastPathComponent().path,
        "--output-format", "txt", "--output-template",
        result.deletingPathExtension().lastPathComponent,
        input.path,
      ]
    case .whisper:
      guard let whisperModel else { throw VoiceFailure.missingModel }
      return [
        "--model", whisperModel, "--language", profile.languageCode, "--output-txt",
        "--output-file", result.deletingPathExtension().path, "--file", input.path,
      ]
    default: throw VoiceFailure.missingModel
    }
  }
}
