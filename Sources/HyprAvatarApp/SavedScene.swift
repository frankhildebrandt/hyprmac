import Foundation
import HyprAvatarControl
import HyprIPC

/// The scene in its file, so that it returns with the next launch.
struct SavedScene {
  let url: URL

  /// The scene of the last run with everything that is still there. A damaged file is ignored.
  func load(_ lights: LightTable, _ addons: [String: Addon], _ files: FileDesk) -> StageState? {
    guard let data = try? Data(contentsOf: url),
      var state = Self.decode(data)
    else { return nil }
    state.restore(lights, addons)
    if let photo = state.photo, !files.photos.store.contains(photo.source) { state.photo = nil }
    state.opening?.dropPhoto(unless: files.photos.store.contains)
    let hasSlide = files.slides.store.contains
    if let display = state.display, !display.pictures.allSatisfy(hasSlide) { state.show(nil) }
    state.deck?.pause()
    if let deck = state.deck, !deck.pictures.allSatisfy(hasSlide) { state.deck = nil }
    return state
  }

  /// A part that this version cannot read falls away, so that it does not cost the whole scene.
  private static func decode(_ data: Data) -> StageState? {
    do { return try JSONDecoder().decode(StageState.self, from: data) } catch {
      guard let part = (error as? DecodingError)?.part,
        var fields = try? Wire.decode(String(decoding: data, as: UTF8.self)),
        fields.removeValue(forKey: part) != nil, let rest = try? Wire.encode(fields)
      else { return nil }
      return decode(Data(rest.utf8))
    }
  }

  func save(_ state: StageState) {
    do { try JSONEncoder().encode(state).write(to: url, options: .atomic) } catch {
      NSLog("%@", error.localizedDescription)
    }
  }
}

extension DecodingError {
  /// The outermost part in which the fault lies.
  fileprivate var part: String? {
    switch self {
    case .typeMismatch(_, let place), .valueNotFound(_, let place), .keyNotFound(_, let place),
      .dataCorrupted(let place):
      place.codingPath.first?.stringValue
    @unknown default: nil
    }
  }
}
