import HyprIPC

/// A picture that fills the wall and the floor behind the scene. It covers the backdrop colour.
package struct Photo: Codable, Equatable, Sendable {
  /// The address of the copy that belongs to HyprAvatar.
  package let source: String
  /// What stays in view when the window cuts the picture, from the left and from the top.
  package var x = 0.5
  package var y = 0.5
  package var zoom = 1.0
  /// The duration belongs to the change that led to this photo.
  package var duration = 2.4

  package init(source: String) { self.source = source }
}

/// Another photo, another crop of the shown one, or both.
package struct PhotoPatch {
  package let file: String?
  private let numbers: Message

  package init(_ json: String) throws {
    var fields = try AddonFunction.decode(json)
    guard !fields.isEmpty else { throw CommandError("Expected a file or a change to the photo") }
    let file = fields.removeValue(forKey: "file")
    self.file = file as? String
    guard file == nil || self.file?.hasPrefix("/") == true else {
      throw CommandError("Expected the absolute path of a picture in file")
    }
    numbers = fields
    _ = try applied(to: nil, source: "")
  }

  /// A different picture starts with the default crop. The source is its copy, if there is a file.
  package func applied(to photo: Photo?, source: String?) throws -> Photo {
    guard let source = source ?? photo?.source else {
      throw CommandError("There is no photo on the stage yet. Name one in file.")
    }
    var next = photo?.source == source ? photo ?? Photo(source: source) : Photo(source: source)
    next.duration = Photo(source: source).duration
    try Photo.numbers.write(numbers, to: &next, owner: "photo")
    return next
  }
}
