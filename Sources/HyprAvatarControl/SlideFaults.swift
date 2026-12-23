import HyprIPC

/// Works on all slides of a talk and reports every fault together with its place, so that they can be corrected at once.
enum SlideFaults {
  private static let limit = 8

  static func map<Slide, Value>(
    _ slides: [Slide], title: (Slide) -> String?, _ work: (Slide) throws -> Value
  ) throws -> [Value] {
    var values: [Value] = []
    var faults: [String] = []
    for (index, slide) in slides.enumerated() {
      do { values.append(try work(slide)) } catch let error as CommandError {
        faults.append("In slide \(index + 1)\(name(title(slide))): " + error.message)
      }
    }
    guard faults.isEmpty else {
      let more = faults.count - limit
      throw CommandError(
        (faults.prefix(limit) + (more > 0 ? ["and \(more) more"] : [])).joined(separator: "\n"))
    }
    return values
  }

  private static func name(_ title: String?) -> String {
    guard let title else { return "" }
    return title.count > 40 ? " (\(title.prefix(40))…)" : " (\(title))"
  }
}
