import Foundation
import HyprAvatarControl
import HyprIPC
import WebKit

/// One compressed picture of a film.
struct FilmPicture: Sendable {
  /// Counted from 0.
  let index: Int
  /// It does not need the ones before.
  let isKey: Bool
  let data: Data
}

/// What the stage has filmed since the last time.
struct FilmPortion: Sendable {
  /// What a decoder needs to know before the first picture. Empty as long as there is none.
  let setup: Data
  let pictures: [FilmPicture]
}

extension FilmPortion {
  /// The answer of the page. A film with a missing picture would still count as complete, so every fault is an error.
  init(_ answer: Any?) throws {
    guard let answer = answer as? Message, let pictures = answer["pictures"] as? [Message]
    else { throw CommandError("The stage returned no pictures") }
    self.pictures = try pictures.map(FilmPicture.init)
    let setup = (answer["setup"] as? String).flatMap { Data(base64Encoded: $0) }
    guard setup?.isEmpty == false || pictures.isEmpty else {
      throw CommandError("The stage returned pictures without their setup")
    }
    self.setup = setup ?? Data()
  }
}

extension FilmPicture {
  fileprivate init(_ answer: Message) throws {
    guard let index = answer["index"] as? Int, let isKey = answer["isKey"] as? Bool,
      let data = (answer["data"] as? String).flatMap({ Data(base64Encoded: $0) })
    else { throw CommandError("The stage returned a damaged picture") }
    self.init(index: index, isKey: isKey, data: data)
  }
}

/// Film on a stage that has no window. Whoever cancels the task also stops the page.
extension StageView {
  /// WebKit slows down pages that nobody sees. A film stage has to keep its pace.
  func prepareForFilm() async throws {
    view.configuration.preferences.inactiveSchedulingPolicy = .none
    while phase == .loading { try await Task.sleep(for: .milliseconds(20)) }
    if case .failed(let reason) = phase { throw CommandError(reason) }
  }

  /// Build every add-on once and return the sizes. One that cannot be built is an error.
  func measure(_ sources: Set<String>) async throws -> [String: Box] {
    var sizes: [String: Box] = [:]
    for source in sources.sorted() {
      let size = try await film("return await film.measure(source)", ["source": source])
      sizes[source] = (size as? [Double]).flatMap(Box.init)
    }
    return sizes
  }

  /// Load the files of a design once. One that is missing is an error.
  func check(_ design: Design) async throws {
    _ = try await film("await film.check(design)", ["design": try Wire.message(design)])
  }

  func open(_ state: Message, _ format: FilmFormat, bitrate: Int) async throws {
    let format: Message = [
      "width": format.width, "height": format.height, "fps": format.fps, "bitrate": bitrate,
    ]
    _ = try await film("await film.open(state, format)", ["state": state, "format": format])
  }

  /// Film these pictures. The changes are the states that begin during them.
  func shoot(_ pictures: Range<Int>, _ changes: [FilmScript.Cue]) async throws -> FilmPortion {
    try await portion(
      "return await film.shoot(changes, first, count)",
      [
        "changes": changes.map { [$0.state, $0.seconds] as [Any] }, "first": pictures.lowerBound,
        "count": pictures.count,
      ])
  }

  func finishFilm() async throws -> FilmPortion { try await portion("return await film.finish()") }

  private func portion(_ script: String, _ values: Message = [:]) async throws -> FilmPortion {
    try FilmPortion(await film(script, values))
  }

  /// Run a script of the film. Whoever cancels gets an answer at once, and loading the page anew ends the script.
  func film(_ script: String, _ values: Message = [:]) async throws -> Any? {
    try Task.checkCancellation()
    let answer = PageAnswer()
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        answer.arrived = { continuation.resume() }
        view.callAsyncJavaScript(
          "const { film } = avatar; " + script, arguments: values, in: nil, in: .page
        ) { answer.give($0) }
      }
    } onCancel: {
      Task { @MainActor in
        answer.give(.failure(CancellationError()))
        load()
      }
    }
    try Task.checkCancellation()
    do { return try answer.result?.get() } catch { throw CommandError(Self.reason(error)) }
  }
}

/// The first answer to a script counts. WebKit may give its own much later, because it notices that a script will
/// never end only when it cleans up the page.
@MainActor private final class PageAnswer {
  private(set) var result: Result<Any, any Error>?
  var arrived: () -> Void = {}

  func give(_ result: Result<Any, any Error>) {
    guard self.result == nil else { return }
    self.result = result
    arrived()
  }
}
