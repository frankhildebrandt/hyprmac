import CoreGraphics
import Testing

@testable import HyprMacKit

struct BundlelessRuleTests {
  private let area = CGRect(x: 0, y: 0, width: 900, height: 900)

  /// Report whether the emulator rule keeps a newly detected window out of the tiling.
  private func floats(bundle: String, title: String) throws -> Bool {
    let rules = try Settings.load(#"rule("", "", true, "Android Emulator")"#).rules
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
    let error = #expect(throws: CommandError.self) { try Settings.load(source) }
    #expect(error?.message == "config.lua:1: A rule without a bundle ID needs a title")
  }
}
