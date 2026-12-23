import Foundation
import HyprIPC

/// The look that a company gives its slides. The page derives everything else, such as readable texts and further colours
/// for charts. Files are named relative to the add-on.
package struct Design: Codable, Equatable, Sendable {
  /// The most important one comes first.
  package let colors: [String]
  /// One colour, or two for a gradient.
  package let background: [String]
  package let ink: String?
  package let soft: String?
  package private(set) var logo: String?
  /// A font of macOS or a file.
  package private(set) var font: String?
  /// A file for titles and other bold texts.
  package private(set) var boldFont: String?
  /// A line at the bottom of every card.
  package let footer: String?

  private static let pictures = ["svg", "png", "jpg", "jpeg", "webp"]
  private static let fonts = ["woff2", "woff", "ttf", "otf"]
  private static let filePattern =
    "^([A-Za-z0-9_-][A-Za-z0-9._ -]*/)*[A-Za-z0-9_-][A-Za-z0-9._ -]*$"

  init(_ value: Any) throws {
    var fields = try ObjectFields(value, in: "design")
    guard let colors = try Self.colors("colors", upTo: 8, from: &fields) else {
      throw CommandError("Expected colors of design with at least the main colour")
    }
    self.colors = colors
    background = try Self.colors("background", upTo: 2, from: &fields) ?? ["#ffffff"]
    ink = try Self.color("ink", from: &fields)
    soft = try Self.color("soft", from: &fields)
    logo = try Self.file("logo", Self.pictures, from: &fields)
    font = try Self.font(from: &fields)
    boldFont = try Self.file("boldFont", Self.fonts, from: &fields)
    footer = try fields.text("footer", limit: 80)
    try fields.finish()
  }

  /// The files that must lie in the folder of the add-on.
  package var files: [String] {
    [logo, font.flatMap { Self.isFile($0, Self.fonts) ? $0 : nil }, boldFont].compactMap(\.self)
  }

  /// The same design with the addresses under which the page finds the files.
  package func located(_ address: (String) -> String) -> Design {
    var design = self
    design.logo = logo.map(address)
    design.font = font.map { files.contains($0) ? address($0) : $0 }
    design.boldFont = boldFont.map(address)
    return design
  }

  private static func colors(
    _ name: String, upTo limit: Int, from fields: inout ObjectFields
  ) throws -> [String]? {
    guard let value = fields.take(name) else { return nil }
    guard let colors = value as? [String], 1...limit ~= colors.count,
      colors.allSatisfy({ ScenePatch.matches($0, ScenePatch.colorPattern) })
    else {
      throw CommandError(
        "Expected \(name) of design as a list of 1 to \(limit) colours such as #0a2540")
    }
    return colors
  }

  private static func color(_ name: String, from fields: inout ObjectFields) throws -> String? {
    guard let value = fields.take(name) else { return nil }
    guard let color = value as? String, ScenePatch.matches(color, ScenePatch.colorPattern) else {
      throw CommandError("Expected \(name) of design as a colour such as #0a2540")
    }
    return color
  }

  private static func file(
    _ name: String, _ types: [String], from fields: inout ObjectFields
  ) throws -> String? {
    guard let value = fields.take(name) else { return nil }
    guard let file = value as? String, isFile(file, types), ScenePatch.matches(file, filePattern)
    else {
      let known = types.joined(separator: ", ")
      throw CommandError(
        "Expected \(name) of design as a file in the folder of the add-on, one of \(known)")
    }
    return file
  }

  private static func font(from fields: inout ObjectFields) throws -> String? {
    guard let font = try fields.text("font", limit: 120) else { return nil }
    guard ScenePatch.matches(font, filePattern) else {
      throw CommandError("Expected font of design as the name of a font or a file of the add-on")
    }
    return font
  }

  private static func isFile(_ name: String, _ types: [String]) -> Bool {
    types.contains(URL(filePath: name).pathExtension.lowercased())
  }
}
