/// The slide on the glass display beside the figure. The figure points at the detail.
package struct Display: Codable, Equatable, Sendable {
  package enum Side: String, CaseIterable, Codable, Sendable { case left, right }
  package enum Size: String, CaseIterable, Codable, Sendable { case normal, large, cinema }
  package enum Projection: String, CaseIterable, Codable, Sendable {
    case unfold, scan, tiles, line
  }
  package enum Transition: String, CaseIterable, Codable, Sendable {
    case dissolve, wipe, slide, cut
  }

  /// The middle of a detail and its size, as shares of the whole slide from the top left.
  package struct Point: Codable, Equatable, Sendable {
    package var x = 0.5
    package var y = 0.5
    /// Without a size the detail gets a round outline.
    package var width = 0.0
    package var height = 0.0
    package init() {}
  }

  /// The address of the copy that belongs to HyprAvatar, or the name of the card.
  package let source: String
  /// Drawn instead of a picture.
  package internal(set) var card: Card?
  /// How many entries of the card are visible. Without a number all of them are.
  package internal(set) var shown: Int?
  /// The entry of the card that the figure points at, counted from 1.
  package internal(set) var focus: Int?
  package var side: Side
  /// Normal beside the figure, large for a talk, or cinema for a picture that counts more than the figure.
  package var size: Size?
  package var zoom = 1.0
  package var point: Point?
  /// A movie starts again at its end. Otherwise the last frame stays.
  package var loop: Bool?
  /// The effect requested when this slide opens the glass.
  package var projection: Projection?
  /// How this slide replaced the previous one.
  package var transition: Transition?

  /// The copies of all pictures that the slide needs.
  package var pictures: [String] { card?.files ?? [source] }

  package init(source: String, side: Side) { (self.source, self.side) = (source, side) }
}

extension Display {
  /// The slide with all its entries, none of which stands out.
  package var whole: Display {
    var whole = self
    (whole.shown, whole.focus) = (nil, nil)
    return whole
  }
}
