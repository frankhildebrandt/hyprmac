import Foundation
import HyprAvatarControl

/// The scene in its file, so that it returns with the next launch.
struct SavedScene {
  let url: URL

  /// The scene of the last run with everything that is still there. A damaged or outdated file is ignored.
  func load(_ lights: LightTable, _ addons: [String: Addon], _ files: FileDesk) -> StageState? {
    guard let data = try? Data(contentsOf: url),
      var state = try? JSONDecoder().decode(StageState.self, from: data)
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

  func save(_ state: StageState) {
    do { try JSONEncoder().encode(state).write(to: url, options: .atomic) } catch {
      NSLog("%@", error.localizedDescription)
    }
  }
}
