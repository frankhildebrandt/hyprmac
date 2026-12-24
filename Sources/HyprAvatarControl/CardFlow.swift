import HyprIPC

extension Card {
  /// Boxes with links between them, for a process or an architecture. The stage finds their places.
  package struct Flow: Codable, Equatable, Sendable {
    static let maxNodes = 12
    static let maxLinks = 24

    package struct Node: Codable, Equatable, Sendable {
      package enum Shape: String, CaseIterable, Codable, Sendable {
        case box, round, decision, store
      }
      static let textLimit = 40
      static let noteLimit = 24

      package let id: String
      package let text: String
      package let shape: Shape?
      package fileprivate(set) var note: String?
      package fileprivate(set) var rating: Rating?

      /// Text alone is a plain box. Links call a box by its text as long as it has no id.
      init(_ value: Any) throws {
        var fields = try ObjectFields(value is String ? ["text": value] : value, in: "nodes")
        text = try fields.required("text", limit: Self.textLimit)
        id = try fields.text("id", limit: Self.textLimit) ?? text
        shape = try fields.choice("shape")
        note = try fields.text("note", limit: Self.noteLimit)
        rating = try fields.choice("rating")
        try fields.finish()
      }
    }

    package struct Link: Codable, Equatable, Sendable {
      static let textLimit = 24

      package fileprivate(set) var from: String
      package fileprivate(set) var to: String
      package let text: String?
      /// Light runs along the link.
      package fileprivate(set) var active: Bool

      fileprivate init(from: String, to: String) {
        (self.from, self.to, text, active) = (from, to, nil, false)
      }

      init(_ value: Any) throws {
        var fields = try ObjectFields(value, in: "links")
        from = try fields.required("from", limit: Node.textLimit)
        to = try fields.required("to", limit: Node.textLimit)
        text = try fields.text("text", limit: Self.textLimit)
        active = try fields.flag("active")
        try fields.finish()
      }
    }

    package private(set) var nodes: [Node]
    package private(set) var links: [Link]

    /// Without links every box leads to the next one. A text is a flowchart of Mermaid.
    init(_ value: Any) throws {
      let value = try (value as? String).map(Mermaid.fields) ?? value
      var fields = try ObjectFields(value, in: "flow")
      let nodes = try Card.list("nodes", 1...Self.maxNodes, fields.take("nodes") ?? [], Node.init)
      let links = try fields.take("links").map {
        try Card.list("links", 0...Self.maxLinks, $0, Link.init)
      }
      try fields.finish()
      self.nodes = nodes
      self.links = links ?? zip(nodes, nodes.dropFirst()).map { Link(from: $0.id, to: $1.id) }
      try check()
      for index in self.links.indices {
        self.links[index].from = known(self.links[index].from)
        self.links[index].to = known(self.links[index].to)
      }
    }

    /// The spelling of nodes. The page compares names letter by letter.
    private func known(_ name: String) -> String { nodes.first { $0.id == name }?.id ?? name }

    private func check() throws {
      var known: Set<String> = []
      for node in nodes where !known.insert(node.id).inserted {
        throw CommandError("In flow two nodes are called \(node.id). Give each its own id.")
      }
      for link in links {
        if let name = [link.from, link.to].first(where: { !known.contains($0) }) {
          let names = nodes.map(\.id).joined(separator: ", ")
          throw CommandError("Unknown node \(name) in links. Expected one of \(names)")
        }
        guard link.from != link.to else {
          throw CommandError("The link of \(link.from) leads back to itself")
        }
      }
    }

    /// Notes, ratings and active links change while the flow is visible.
    var withoutLiveParts: Self {
      var flow = self
      for index in nodes.indices { (flow.nodes[index].note, flow.nodes[index].rating) = (nil, nil) }
      for index in links.indices { flow.links[index].active = false }
      return flow
    }
  }
}
