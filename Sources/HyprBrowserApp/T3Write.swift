import Foundation
import HyprIPC
import HyprT3

struct T3Receipt {
  enum State: String { case pending, sent, launched, failed, unconfirmed, reviewed }
  enum Lookup: String { case unsupported, pendingOrUnknown }
  let operation: String
  var lookup: Lookup?
  let id = UUID()
  var state: State = .pending
}

struct T3Write {
  enum Target {
    case thread(T3ThreadID, UUID)
    case project(T3ProjectID)

    var operation: String {
      switch self {
      case .project: "launch"
      case .thread: "send"
      }
    }
  }

  let message: String
  let target: Target
}

extension T3Connection {
  /// Only the originating connection owns the payload. Reads cannot clear an uncertain write.
  func write(_ message: String, to target: T3Write.Target) throws -> Message {
    guard outstanding == nil else { throw CommandError("Check the previous T3 request first") }
    let request = T3Receipt(operation: target.operation)
    receipt = request
    outstanding = T3Write(message: message, target: target)
    let view: T3ViewState?
    switch target {
    case .thread(_, let tab):
      view = views[tab]
      view?.delivery = .pending
    case .project:
      view = nil
      catalog.launched = nil
    }
    run {
      do {
        switch target {
        case .thread(let id, _):
          try await self.client.send(message, to: id, clientRequestID: request.id)
          self.receipt?.state = .sent
          view?.delivery = .sent
        case .project(let id):
          let result = try await self.client.launch(message, in: id, clientRequestID: request.id)
          self.catalog.launched = T3Entry(item: result)
          self.receipt?.state = .launched
        }
        self.outstanding = nil
      } catch T3Error.unconfirmed {
        self.receipt?.state = .unconfirmed
        view?.delivery = .unknown
      } catch {
        self.receipt?.state = .failed
        self.outstanding = nil
        view?.delivery = nil
        throw error
      }
    }
    return ["accepted": true, "requestID": request.id.uuidString]
  }

  func lookup(_ id: String) throws {
    guard let receipt, receipt.id == UUID(uuidString: id), receipt.state == .unconfirmed,
      case .project(let project) = outstanding?.target
    else { throw CommandError("No matching unconfirmed launch") }
    run {
      switch try await self.client.lookupLaunch(clientRequestID: receipt.id, in: project) {
      case .found(let target):
        guard target.environmentID == project.environmentID else { throw T3Error.invalidResponse }
        self.catalog.launched = T3Entry(item: target)
        self.receipt?.state = .launched
        self.receipt?.lookup = nil
        self.outstanding = nil
      case .pendingOrUnknown: self.receipt?.lookup = .pendingOrUnknown
      case .unsupported: self.receipt?.lookup = .unsupported
      }
    }
  }

  func reviewed(_ id: String) throws {
    guard let receipt, receipt.id == UUID(uuidString: id), receipt.state == .unconfirmed else {
      throw CommandError("No matching unconfirmed request")
    }
    if case .thread(_, let tab) = outstanding?.target { views[tab]?.delivery = nil }
    self.receipt?.state = .reviewed
    outstanding = nil
  }
}
