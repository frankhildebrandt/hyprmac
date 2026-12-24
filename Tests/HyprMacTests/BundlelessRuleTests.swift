import CoreGraphics
import Foundation
import Testing

@testable import HyprMacKit

struct BundlelessRuleTests {
  private let area = CGRect(x: 0, y: 0, width: 900, height: 900)

  private func rules(_ source: String) throws -> [Rule] {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try source.write(to: url, atomically: true, encoding: .utf8)
    var settings = Settings()
    try settings.reload(url)
    return settings.rules
  }

  /// Report whether the emulator rule keeps a newly detected window out of the tiling.
  private func floats(bundle: String, title: String) throws -> Bool {
    let rules = try rules(#"rule("", "", true, "Android Emulator")"#)
    var desktop = Desktop()
    desktop.connect(["d": area], primary: "d", native: ["d": "work"], rules: [:])
    desktop.discover("window", on: "d", bundle: bundle, title: title, frame: area, rules: rules)
    return desktop.current.floating["window"] == area
  }

  @Test func aTitleRuleFloatsAMatchingWindowWithoutABundleID() throws {
    #expect(try floats(bundle: "", title: "Android Emulator - Pixel:5554"))
  }

  @Test func aTitleRuleLeavesOtherWindowsWithoutABundleIDTiled() throws {
    #expect(try !floats(bundle: "", title: "Extended Controls"))
  }

  @Test func aRuleWithoutABundleIDIgnoresAppsThatHaveOne() throws {
    #expect(try !floats(bundle: "com.example.editor", title: "Android Emulator - Pixel:5554"))
  }

  @Test(arguments: [#"rule("", "", true)"#, #"rule("", "", true, "")"#])
  func aRuleWithoutABundleIDNeedsATitle(_ source: String) {
    let error = #expect(throws: CommandError.self) { try rules(source) }
    #expect(error?.message == "A rule without a bundle ID needs a title")
  }
}
