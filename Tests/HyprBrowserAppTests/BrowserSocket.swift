import Foundation
import HyprIPC

/// Keep the cooperative pool available for the server's asynchronous work.
func browserSocketReply(_ request: String, session: UUID) async throws -> String {
  try await withCheckedThrowingContinuation { continuation in
    DispatchQueue(label: "HyprBrowserAppTests.socket").async {
      continuation.resume(with: Result { try Endpoint.browser.call(request, session: session) })
    }
  }
}
