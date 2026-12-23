import Foundation
import HyprIPC

/// A talk in a file of its own, as Markdown or as the JSON object of avatar.deck.open.
package enum TalkFile {
  package static let types = ["md", "markdown", "json"]

  /// Put the slides of the named file into the command. Its other fields win over those of the file.
  package static func expanded(_ json: String, read: (String) throws -> String) throws -> String {
    guard var fields = try? Wire.decode(json), let path = fields["file"] as? String,
      path.hasPrefix("/")
    else { return json }
    let file = URL(filePath: path)
    guard types.contains(file.pathExtension.lowercased()) else { return json }
    let isMarkdown = file.pathExtension.lowercased() != "json"
    let text = try read(path)
    var talk = isMarkdown ? try MarkdownTalk.fields(text) : try show(text, path)
    guard talk["file"] == nil, let slides = talk["slides"] as? [Any], !slides.isEmpty else {
      throw CommandError("There are no slides in " + path)
    }
    talk["slides"] = slides.map { located($0, beside: file, isEncoded: isMarkdown) }
    fields["file"] = nil
    return try Wire.encode(talk.merging(fields) { $1 })
  }

  private static func show(_ text: String, _ path: String) throws -> Message {
    guard let talk = try? Wire.decode(text) else {
      throw CommandError("Expected a JSON object in " + path)
    }
    return talk
  }

  /// Pictures and movies can be named relative to the file. Markdown writes blanks as %20.
  private static func located(_ value: Any, beside file: URL, isEncoded: Bool) -> Any {
    guard var slide = value as? Message else { return value }
    func complete(_ name: String, in fields: inout Message) {
      guard let path = fields[name] as? String, !path.contains("://") else { return }
      let plain = isEncoded ? path.removingPercentEncoding ?? path : path
      fields[name] = URL(filePath: plain, relativeTo: file).standardizedFileURL.path
    }
    complete("file", in: &slide)
    if var card = slide["card"] as? Message {
      complete("picture", in: &card)
      card["pictures"] = (card["pictures"] as? [Any])?.map { value in
        var picture = value as? Message ?? ["file": value]
        complete("file", in: &picture)
        return picture
      }
      slide["card"] = card
    }
    return slide
  }
}
