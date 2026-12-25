import Foundation

/// Writes numbers as words of a language, for a voice that stumbles over digits. What is no plain number, such as a
/// version, stays as it is.
struct SpokenNumbers {
  private let locale: Locale
  private let speller = NumberFormatter()

  init(language: String) {
    locale = Locale(identifier: language)
    speller.locale = locale
    speller.numberStyle = .spellOut
  }

  func words(for text: String) -> String {
    text.replacing(/\b\d{1,2}\.\d{1,2}\.\d{4}\b/) { date(String($0.output)) }
      .replacing(/(?<before>^|[^\p{L}\p{N}.,])(?<number>\d+(?:[.,]\d+)*)(?!\.?\p{N}|\p{L}|\.\s)/) {
        $0.before + number(String($0.number))
      }
  }

  /// The month as a word, so that only day and year are left.
  private func date(_ text: String) -> String {
    let format = DateFormatter()
    format.locale = locale
    format.dateFormat = "d.M.yyyy"
    guard let date = format.date(from: text) else { return text }
    format.setLocalizedDateFormatFromTemplate("dMMMMyyyy")
    return format.string(from: date)
  }

  /// The spelled words of ICU hold invisible hyphens.
  private func number(_ text: String) -> String {
    let (group, point) = (locale.groupingSeparator ?? ",", locale.decimalSeparator ?? ".")
    let parts = text.components(separatedBy: point)
    let digits = parts[0].components(separatedBy: group)
    let isGrouped = digits.count == 1 || digits.dropFirst().allSatisfy { $0.count == 3 }
    let whole = digits.joined()
    guard parts.count <= 2, isGrouped, whole.count <= 12, whole == "0" || !whole.hasPrefix("0"),
      let value = Decimal(string: ([whole] + parts.dropFirst()).joined(separator: ".")),
      let words = speller.string(from: value as NSDecimalNumber)
    else { return text }
    return words.replacing("\u{AD}", with: "")
  }
}
