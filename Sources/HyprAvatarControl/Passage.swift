/// A text that a figure says aloud.
package struct Passage: Hashable, Sendable {
  package let text: String
  /// Every ID that the slides of a talk have put on the stage up to here. Some of them are rooms or designs. Missing
  /// if the text belongs to no talk, so that the figure on the stage says it.
  package let uses: [String]?

  package init(_ text: String, uses: [String]? = nil) { (self.text, self.uses) = (text, uses) }

  /// Everything that the slides say. A command may have put another figure on the current slide, which then also goes
  /// on with the talk.
  static func all(in slides: [Deck.Slide], now: (index: Int, figure: String)? = nil) -> [Passage] {
    var uses: [String] = []
    return slides.enumerated().compactMap { index, slide in
      uses += (slide.commands ?? []).filter { $0[0] == AvatarCommand.use.rawValue }.map { $0[1] }
      if let now, now.index == index { uses = [now.figure] }
      return slide.silent == true ? nil : slide.say.map { Passage($0, uses: uses) }
    }
  }
}
