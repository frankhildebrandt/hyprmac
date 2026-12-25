extension Speech {
  /// What a person says in a recording from this second on. Without a transcript there is nothing to read.
  package init(
    _ transcript: Transcript, from start: Double, after last: Speech?, subtitles: Bool
  ) {
    let rest = Transcript(
      language: transcript.language, seconds: transcript.seconds,
      words: transcript.words.filter { $0.start >= start })
    self.init(
      serial: (last?.serial ?? 0) + 1,
      phrases: rest.sentences.flatMap { Self.phrases(of: $0, from: start) },
      subtitles: subtitles ? nil : false)
  }

  /// Every phrase begins with its first word and ends with its last one.
  private static func phrases(of sentence: [Transcript.Word], from start: Double) -> [Phrase] {
    var rest = sentence[...]
    return parts(sentence.map(\.text).joined(separator: " ")).compactMap { text in
      let own = rest.prefix(text.split(separator: " ").count)
      rest = rest.dropFirst(own.count)
      guard let first = own.first, let last = own.last else { return nil }
      return Phrase(
        text: text, start: first.start - start, end: last.end - start,
        words: own.map { Span(start: $0.start, end: $0.end).moved(by: -start) })
    }
  }
}
