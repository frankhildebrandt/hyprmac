import Foundation
import HyprIPC

enum DictationPacket: Codable, Sendable {
  /// `modes` is only sent when Shift changes the mode. Then HyprMac may answer with `mode`.
  case configure(rightOption: Bool, modes: Bool?)
  case ready(Bool)
  case capture(diagnostics: Bool?)
  case target(FieldTicket?, report: FieldFeedback?)
  case check(UUID)
  case precedingText(id: UUID, bundle: String)
  case context(id: UUID, bundle: String, text: String?, report: FieldFeedback?)
  case insert(UUID, String)
  case result(Bool, report: FieldFeedback?)
  case discard
  case start, stop, cancel, mode
}

extension LocalChannel {
  func post(_ message: DictationPacket) {
    guard let data = try? JSONEncoder().encode(message) else { return close() }
    send(String(decoding: data, as: UTF8.self))
  }
}

/// One private conversation with the signed companion. This is separate from the
/// public Command API, which cannot obtain tickets or submit dictated text.
@MainActor package final class DictationService {
  private var server: LocalServer?
  private var channel: LocalChannel?
  private var option: OptionMonitor?
  private let access: DictationAccess
  package static var directory: URL {
    Endpoint.desktop.directory(session: nil).appending(path: "voice")
  }

  package init(
    directory: URL = DictationService.directory, access: DictationAccess = .init(),
    verify: @escaping LocalChannel.Check = { VoicePeer.voice.accepts($0) }
  ) throws {
    self.access = access
    server = try LocalChannel.listen(directory: directory, verify: verify) {
      [weak self] connection in
      Task { @MainActor in self?.accept(connection) }
    }
  }

  private func accept(_ connection: LocalChannel) {
    guard server != nil else { return connection.close() }
    disconnect()
    channel = connection
    Task { [weak self] in
      for await line in connection.lines {
        guard let self, channel === connection,
          let packet = try? JSONDecoder().decode(DictationPacket.self, from: Data(line.utf8))
        else { break }
        await handle(packet, from: connection)
      }
      if self?.channel === connection { self?.disconnect() }
    }
  }

  private func handle(_ packet: DictationPacket, from peer: LocalChannel) async {
    switch packet {
    case .configure(let rightOption, let modes):
      option?.stop()
      option = nil
      let trusted = access.trusted()
      peer.post(.ready(trusted))
      if trusted && rightOption {
        option = OptionMonitor(modes: modes == true) { [weak peer, weak access] command in
          switch command {
          case .start: peer?.post(.start)
          case .stop: peer?.post(.stop)
          case .mode: peer?.post(.mode)
          case .cancel:
            access?.cancelContext()
            peer?.post(.cancel)
          default: break
          }
        }
      }
    case .capture(let requested):
      let diagnostics = requested == true ? FieldDiagnostics() : nil
      let ticket = await access.capture(diagnostics: diagnostics)
      peer.post(.target(ticket, report: ticket == nil ? diagnostics?.feedback : nil))
    case .check(let id):
      let matches = access.matches(id)
      peer.post(.result(matches, report: matches ? nil : access.diagnostics(for: id)?.feedback))
    case .precedingText(let id, let bundle):
      let text = access.precedingText(id, bundle: bundle)
      peer.post(
        .context(
          id: id, bundle: bundle, text: text,
          report: access.diagnostics(for: id, bundle: bundle)?.feedback))
    case .insert(let id, let words):
      let diagnostics = access.diagnostics(for: id)
      let delivered = await access.deliver(words, id: id)
      peer.post(.result(delivered, report: diagnostics?.feedback))
    case .discard: access.discard()
    default: peer.close()
    }
  }

  package func reset() {
    option?.reset()
    access.cancelContext()
    channel?.post(.cancel)
  }

  private func disconnect() {
    channel?.close()
    channel = nil
    option?.stop()
    option = nil
    access.discard()
  }

  package func stop() {
    server?.stop()
    server = nil
    disconnect()
  }
}
