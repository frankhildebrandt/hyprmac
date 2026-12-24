import Foundation

/// An answer of Jira as acli prints it.
enum JiraFixture {
  static func answer(_ tickets: [String] = []) -> Data {
    Data("[\(tickets.joined(separator: ","))]".utf8)
  }

  static func ticket(
    _ key: String, status: String = "In Progress", category: String = "indeterminate"
  ) -> String {
    #"""
    {"id":"1","key":"\#(key)","names":null,"fields":{"summary":"Ticket \#(key)",
    "status":{"name":"\#(status)","statusCategory":{"id":4,"key":"\#(category)"}}}}
    """#
  }
}
