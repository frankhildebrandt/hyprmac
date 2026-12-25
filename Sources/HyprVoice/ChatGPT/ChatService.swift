import Foundation

package struct ChatModel: Identifiable, Sendable, Equatable {
  package let slug, name: String
  package var id: String { slug }
}

@MainActor package struct ChatService {
  typealias Send = @MainActor (URLRequest) async throws -> ChatResponse
  static var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
  }

  let send: Send
  package init(
    send: @escaping @MainActor (URLRequest) async throws -> ChatResponse = ChatResponse.load
  ) {
    self.send = send
  }

  private func request(_ route: String, access: String) -> URLRequest {
    var request = URLRequest(url: URL(string: ChatLogin.resource + route)!)
    request.setValue("Bearer " + access, forHTTPHeaderField: "Authorization")
    return request
  }

  package func models(access: String) async throws -> [ChatModel] {
    struct Entry: Decodable {
      let slug, visibility, displayName: String?
    }
    struct Listing: Decodable { let models: [Entry] }
    let result = try await send(request("/models", access: access))
    try result.requireSuccess()
    let list = try Self.decoder.decode(Listing.self, from: result.data)
    var seen = Set<String>()
    return list.models.compactMap { item in
      guard item.visibility == "list", let id = item.slug, !id.isEmpty,
        let name = item.displayName, !name.isEmpty, seen.insert(id).inserted
      else { return nil }
      return ChatModel(slug: id, name: name)
    }
  }

  package func revise(
    _ words: String, instructions: String, model: String, access: String
  ) async throws -> String {
    var call = request("/responses", access: access)
    call.httpMethod = "POST"
    call.setValue("application/json", forHTTPHeaderField: "Content-Type")
    call.setValue("text/event-stream", forHTTPHeaderField: "Accept")
    call.httpBody = try JSONSerialization.data(
      withJSONObject: [
        "model": model, "store": false, "stream": true, "instructions": instructions,
        "input": [["role": "user", "content": words]],
      ] as [String: Any])
    let response = try await send(call)
    try response.requireSuccess()
    return try response.completed()
  }
}
