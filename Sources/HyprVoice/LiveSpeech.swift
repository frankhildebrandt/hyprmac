import Foundation

/// OpenAI Realtime transcription, with one manually committed turn per hold.
struct LiveSpeech: Sendable {
  static let model = "gpt-live-transcribe"
  let key: String
  let hints: @MainActor @Sendable () async throws -> ([String], String?)
  let connect: @Sendable (URLRequest) -> any LiveConnection
  let valid: @MainActor @Sendable () async -> Bool

  func transcribe(
    _ audio: AsyncStream<Data>, locale: String, partial: @escaping @Sendable (String) -> Void
  ) async throws -> String {
    try VoiceKey.openai.validate(key)
    try await checkTarget()
    var request = URLRequest(
      url: URL(string: "wss://api.openai.com/v1/realtime?intent=transcription")!)
    request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
    let socket = connect(request)
    return try await withTaskCancellationHandler {
      defer { socket.close() }
      do {
        try await expect("session.created", from: socket)
        let (keywords, prompt) = try await hints()
        try await socket.send(configuration(locale: locale, keywords: keywords, prompt: prompt))
        try await expect("session.updated", from: socket)
        return try await turn(audio, over: socket, partial: partial)
      } catch {
        try Task.checkCancellation()
        throw error as? VoiceFailure ?? .service
      }
    } onCancel: {
      socket.close()
    }
  }

  private func turn(
    _ audio: AsyncStream<Data>, over socket: any LiveConnection,
    partial: @escaping @Sendable (String) -> Void
  ) async throws -> String {
    try await withThrowingTaskGroup(of: String?.self) { group in
      group.addTask {
        try await upload(audio, to: socket)
        return nil
      }
      group.addTask { try await LiveEvent.transcript(from: socket, partial: partial) }
      defer {
        group.cancelAll()
        socket.close()
      }
      var final: String?
      for try await result in group {
        if let result { final = result }
      }
      guard let final else { throw VoiceFailure.service }
      return final
    }
  }

  /// Combine callbacks into 100 ms of mono PCM16. Release also sends the remaining samples.
  private func upload(_ audio: AsyncStream<Data>, to socket: any LiveConnection) async throws {
    let packetSize = VoiceModel.openaiLive.sampleRate * 2 / 10
    var pending = Data()
    func append(_ bytes: Data) async throws {
      try await checkTarget()
      try await socket.send(
        #"{"type":"input_audio_buffer.append","audio":"\#(bytes.base64EncodedString())"}"#)
    }
    for await bytes in audio {
      pending.append(bytes)
      while pending.count >= packetSize {
        try await append(pending.prefix(packetSize))
        pending.removeFirst(packetSize)
      }
    }
    if !pending.isEmpty { try await append(pending) }
    try await checkTarget()
    try await socket.send(#"{"type":"input_audio_buffer.commit"}"#)
  }

  private func checkTarget() async throws {
    try Task.checkCancellation()
    guard await valid() else { throw VoiceFailure.noTarget }
    try Task.checkCancellation()
  }

  private func configuration(locale: String, keywords: [String], prompt: String?) throws -> String {
    var transcription: [String: Any] = [
      "model": Self.model, "languages": [VoiceProfile.languageCode(for: locale)], "delay": "low",
    ]
    if !keywords.isEmpty { transcription["keywords"] = keywords }
    if let prompt { transcription["prompt"] = prompt }
    let input: [String: Any] = [
      "format": ["type": "audio/pcm", "rate": VoiceModel.openaiLive.sampleRate],
      "transcription": transcription,
      "turn_detection": NSNull(),
    ]
    let event: [String: Any] = [
      "type": "session.update",
      "session": ["type": "transcription", "audio": ["input": input]],
    ]
    return String(decoding: try JSONSerialization.data(withJSONObject: event), as: UTF8.self)
  }

  private func expect(_ type: String, from socket: any LiveConnection) async throws {
    let event = try await LiveEvent.next(from: socket)
    guard event.type == type else { throw VoiceFailure.service }
  }
}
