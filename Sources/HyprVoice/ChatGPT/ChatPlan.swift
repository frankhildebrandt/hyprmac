import AppKit
import Observation

@MainActor @Observable package final class ChatPlan {
  struct Records: Codable {
    let host: String
    var items = [ChatAccount]()
    var selected: String?
    var welcomed = Set<String>()
  }

  private let storage: ChatStorage
  private let open: @MainActor (URL) -> Bool
  let service: ChatService
  var records: Records?
  private(set) var session = UUID()
  package var accounts: [ChatAccount] { records?.items ?? [] }
  package var active: ChatAccount? { accounts.first { $0.id == records?.selected } }
  package internal(set) var busy = false
  package internal(set) var failure: ChatFailure?
  package internal(set) var models = [ChatModel]()
  package var welcome = false

  convenience init() {
    self.init(service: ChatService(), storage: .local, open: { NSWorkspace.shared.open($0) })
  }

  package init(service: ChatService, storage: ChatStorage, open: @escaping @MainActor (URL) -> Bool)
  {
    self.service = service
    self.storage = storage
    self.open = open
  }

  package func restore() {
    guard records == nil else { return }
    do {
      if let data = try storage.load() {
        records = try JSONDecoder().decode(Records.self, from: data)
      } else {
        records = Records(host: "urn:uuid:" + UUID().uuidString.lowercased())
      }
    } catch { failure = .storage }
  }

  func save(_ updated: Records) throws {
    do { try storage.save(JSONEncoder().encode(updated)) } catch { throw ChatFailure.storage }
    records = updated
  }

  package func signIn(existing: ChatAccount? = nil) async {
    guard !busy else { return }
    restore()
    guard var updated = records else { return }
    let prior = updated.items.first { $0.id == existing?.id }
    guard existing == nil || prior != nil else { return }
    busy = true
    defer { busy = false }
    failure = nil
    do {
      try save(updated)
      let account = try await service.authenticate(host: updated.host, prior: prior, open: open)
      let first = account.canUsePlan && updated.welcomed.insert(account.id).inserted
      do {
        try Task.checkCancellation()
        if let index = updated.items.firstIndex(where: { $0.id == account.id }) {
          guard updated.items[index].identity.subject == account.identity.subject
          else { throw ChatFailure.signIn }
          updated.items[index] = account
        } else {
          updated.items.append(account)
        }
        updated.selected = account.id
        try save(updated)
      } catch {
        _ = await Task { await service.revoke(account.grant?.refresh, client: account.id) }.value
        throw error
      }
      models = []
      session = UUID()
      welcome = first
      guard account.canUsePlan, let access = account.grant?.access else {
        throw ChatFailure.permission
      }
      try await loadModels(access)
    } catch {
      // The user gave up on this account. The active one stays usable.
      if !Task.isCancelled { report(error) }
    }
  }

  package func signOut() async {
    guard !busy, var updated = records,
      let index = updated.items.firstIndex(where: { $0.id == updated.selected })
    else { return }
    busy = true
    defer { busy = false }
    let previous = updated.items[index]
    updated.items[index].grant = nil
    updated.selected = nil
    session = UUID()
    models = []
    welcome = false
    let ended = await service.revoke(previous.grant?.refresh, client: previous.id)
    records = updated
    do {
      try save(updated)
      failure = ended ? nil : .unconfirmedRevocation
    } catch { failure = .storage }
  }
}
