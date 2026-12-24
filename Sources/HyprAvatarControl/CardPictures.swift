import HyprIPC

extension Card {
  /// One of several pictures that stand side by side, such as before and after.
  package struct Picture: Codable, Equatable, Sendable {
    static let range = 2...4
    static let labelLimit = 60

    /// First the path of the file, then the address of the copy.
    package fileprivate(set) var file: String
    package let label: String?

    /// The path alone is a picture without a label.
    init(_ value: Any) throws {
      var fields = try ObjectFields(value is String ? ["file": value] : value, in: "pictures")
      guard let file = try fields.path("file", of: "a picture") else {
        throw CommandError("Expected file of pictures")
      }
      self.file = file
      label = try fields.text("label", limit: Self.labelLimit)
      try fields.finish()
    }
  }

  /// Every picture or song that the card needs, in a fixed order.
  package var files: [String] {
    pictures?.map(\.file) ?? [song?.file ?? picture].compactMap(\.self)
  }

  /// Take the addresses of the copies in the order of files.
  mutating func use(_ copies: [String]) throws {
    if let copy = copies.first, song != nil {
      song?.file = copy
      try song?.checkLength()
      return
    }
    guard
      copies.allSatisfy({
        TimedSource.movie.seconds($0) == nil && TimedSource.song.seconds($0) == nil
      })
    else {
      throw CommandError("A card shows only pictures. Name a movie in file and a sound in song.")
    }
    guard pictures != nil else {
      picture = copies.first ?? picture
      return
    }
    for (index, copy) in copies.enumerated() { pictures?[index].file = copy }
  }
}
