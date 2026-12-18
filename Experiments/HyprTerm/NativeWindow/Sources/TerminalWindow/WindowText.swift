import Foundation
import HyprConfig

public struct WindowText: Sendable {
  private let text: AppText

  /// Loading is restricted to the manual window's single language declaration.
  public init(config: URL, bundle: Bundle = .main) {
    text = AppText(Self.language(config), bundle: bundle)
  }

  public func callAsFunction(_ english: String) -> String { text(english) }

  private static func language(_ file: URL) -> AppLanguage? {
    guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    else { return nil }
    let declarations = #"setfenv(config, {option=record("option")})"#
    guard let options = try? LuaReader.read(file, declarations: declarations),
      options.count == 1, let fields = options.first, fields.count == 3,
      fields[0] == "option", fields[1] == "language"
    else { return nil }
    return AppLanguage(rawValue: fields[2])
  }
}
