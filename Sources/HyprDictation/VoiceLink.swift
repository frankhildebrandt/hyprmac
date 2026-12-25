import Foundation
import HyprIPC

/// Allow one request at a time. A timeout ends the stream so a late reply can
/// never be taken as permission for another dictation.
@MainActor package final class VoiceLink {
  private enum ReadPermission {
    case capturing
    case available(UUID, String)
    case requested(UUID)
  }

  private let channel: LocalChannel
  private var reply: CheckedContinuation<DictationPacket?, Never>?
  private var timeout: Task<Void, Never>?
  private var closed = false
  private var permission: ReadPermission?
  package var ended: () -> Void = {}
  package var action: (VoiceCommand) -> Void = { _ in }

  package static func connect(
    directory: URL = DictationService.directory, rightOption: Bool, modes: Bool = false,
    verify: @escaping LocalChannel.Check = { VoicePeer.desktop.accepts($0) }
  ) async throws -> VoiceLink {
    let channel = try await LocalChannel.connect(directory: directory, verify: verify)
    let link = VoiceLink(channel)
    guard
      case .ready(true) = await link.ask(
        .configure(rightOption: rightOption, modes: modes ? true : nil)),
      !link.closed, !Task.isCancelled
    else {
      link.close()
      throw CommandError("HyprMac dictation access unavailable")
    }
    return link
  }

  private init(_ channel: LocalChannel) {
    self.channel = channel
    Task { [weak self] in
      for await line in channel.lines {
        guard let self, !closed,
          let message = try? JSONDecoder().decode(DictationPacket.self, from: Data(line.utf8))
        else { break }
        switch message {
        case .start: action(.start)
        case .stop: action(.stop)
        case .mode: action(.mode)
        case .cancel:
          permission = nil
          action(.cancel)
        default:
          guard let pending = reply else { return close() }
          reply = nil
          timeout?.cancel()
          pending.resume(returning: message)
        }
      }
      self?.close()
    }
  }

  private func ask(_ request: DictationPacket) async -> DictationPacket? {
    guard !closed, !Task.isCancelled, reply == nil else { return nil }
    return await withCheckedContinuation { pending in
      reply = pending
      timeout = Task { [weak self] in
        do { try await Task.sleep(for: .seconds(4)) } catch { return }
        self?.close()
      }
      channel.post(request)
    }
  }

  package func capture() async -> Target? {
    permission = .capturing
    guard case .target(let handle?) = await ask(.capture), case .capturing = permission,
      !Task.isCancelled
    else {
      permission = nil
      return nil
    }
    let available = handle.supportsPrecedingText == true && handle.pid > 0 && !handle.bundle.isEmpty
    permission = available ? .available(handle.id, handle.bundle) : nil
    return handle.target
  }

  /// Request once after a confirmed start. Older peers would close on an unknown packet.
  package func precedingText(_ id: UUID) async -> String? {
    guard case .available(id, let bundle) = permission else { return nil }
    permission = .requested(id)
    guard
      case .context(id, bundle, let text?) = await ask(.precedingText(id: id, bundle: bundle)),
      case .requested(id) = permission, !Task.isCancelled
    else { return nil }
    return FieldReader.validated(text)
  }

  package func matches(_ id: UUID) async -> Bool {
    guard case .result(true) = await ask(.check(id)) else { return false }
    return true
  }

  package func deliver(_ text: String, to id: UUID) async -> Bool {
    switch permission {
    case .available(id, _), .requested(id): permission = nil
    default: break
    }
    guard case .result(true) = await ask(.insert(id, text)) else { return false }
    return true
  }

  package func discard() {
    permission = nil
    channel.post(.discard)
  }

  package func close() {
    guard !closed else { return }
    closed = true
    permission = nil
    channel.close()
    timeout?.cancel()
    reply?.resume(returning: nil)
    reply = nil
    ended()
  }

  deinit { channel.close() }
}
