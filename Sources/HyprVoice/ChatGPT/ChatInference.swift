import Foundation
import HyprOAuth

extension ChatPlan {
  /// Capture this registration when recording starts. A later sign-in cannot take over a dictation.
  package func proofreader(model: String?) -> VoiceRuntime.Proofreader? {
    restore()
    guard !busy, failure == nil, active?.canUsePlan == true else { return nil }
    return { [weak self, session] words, valid in
      guard let self, self.session == session, !self.busy, self.failure == nil else {
        throw CancellationError()
      }
      self.busy = true
      defer { self.busy = false }
      do {
        let access = try await self.accessToken()
        if self.models.isEmpty { try await self.loadModels(access) }
        guard let chosen = model ?? self.models.first?.slug,
          self.models.contains(where: { $0.slug == chosen }),
          await valid(), !Task.isCancelled
        else { throw CancellationError() }
        return try await self.service.revise(words, model: chosen, access: access)
      } catch {
        self.report(error)
        throw error
      }
    }
  }

  package func refreshCatalog() async {
    guard !busy, active?.canUsePlan == true else { return }
    busy = true
    defer { busy = false }
    do {
      try await loadModels(accessToken())
      failure = nil
    } catch { report(error) }
  }

  /// A cancelled request says nothing about ChatGPT, and URLSession reports it as an error of its own.
  /// A definite answer still counts, because a token renewal finishes after the cancellation.
  func report(_ error: any Error) {
    let reason = error as? ChatFailure ?? .unavailable
    let cancelled = error is CancellationError || Task.isCancelled
    if !cancelled || reason != .unavailable { failure = reason }
  }

  func loadModels(_ access: String) async throws {
    let list = try await service.models(access: access)
    guard !list.isEmpty else { throw ChatFailure.unavailable }
    models = list
  }

  /// The single UI instance serializes refreshes. Finish persisting a rotation even after cancellation.
  private func accessToken() async throws -> String {
    guard var updated = records,
      let index = updated.items.firstIndex(where: { $0.id == updated.selected }),
      updated.items[index].canUsePlan, let grant = updated.items[index].grant,
      let access = grant.access
    else { throw ChatFailure.signIn }
    if grant.expires.timeIntervalSinceNow > 30 { return access }
    guard let token = grant.refresh else { throw ChatFailure.signIn }
    let id = updated.items[index].id
    let body = OAuthForm.request(
      ChatLogin.token,
      [
        "grant_type": "refresh_token", "refresh_token": token,
        "client_id": id, "resource": ChatLogin.resource,
      ])
    try Task.checkCancellation()
    let response = try await Task { try await service.send(body) }.value
    if response.status == 400 { throw ChatFailure.signIn }
    try response.requireSuccess()
    let fresh = try ChatService.decoder.decode(ChatTokens.self, from: response.data).grant(
      previous: grant)
    updated.items[index].grant = fresh
    do { try save(updated) } catch {
      _ = await Task { await service.revoke(fresh.refresh, client: id) }.value
      throw error
    }
    guard updated.items[index].canUsePlan, let renewed = fresh.access else {
      throw ChatFailure.permission
    }
    try Task.checkCancellation()
    return renewed
  }
}
