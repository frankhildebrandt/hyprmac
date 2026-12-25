import AVFoundation
import HyprDictation

extension VoiceRuntime {
  /// Without a key, a pause ends the dictation.
  package func activate() throws {
    try execute(.start)
    pause = SpeechPause()
  }

  package var canActivate: Bool {
    state.dictation.phase == .idle && opening == nil && state.pending == nil
      && state.confirmation == nil
  }

  func record(_ level: Double) {
    let time = clock()
    state.trace.record(level, at: time)
    guard state.dictation.phase == .listening, let decision = pause?.record(level, at: time) else {
      return
    }
    pause = nil
    switch decision {
    case .finish: try? release()
    case .cancel: clear()
    }
    changed()
  }
}

extension VoiceHost {
  func prepareActivation() {
    activation.capture = {
      guard !Microphone.defaultIsWireless else { throw VoiceFailure.microphone }
      let microphone = Microphone(model: .apple)
      return (microphone.start(), { microphone.stop() })
    }
    let engine = ActivationEngine()
    activation.spot = { try await engine.wait(for: $0, in: $1) }
    activation.heard = { [weak self] in self?.startHandsFree() }
  }

  func updateActivation() {
    let ready = awake && setup.microphone && setup.hasAccess && runtime.canActivate
    let phrase = ready ? setup.effective.activation : nil
    activation.update(phrase)
    runtime.state.awaited = Microphone.defaultIsWireless ? nil : phrase
  }

  private func startHandsFree() {
    do { try runtime.activate() } catch let failure as VoiceFailure {
      runtime.state.failure = failure
      present()
    } catch { present() }
  }
}

extension Microphone {
  /// Headphones drop to telephone quality as long as their microphone is open.
  static var defaultIsWireless: Bool {
    let type = AVCaptureDevice.default(for: .audio)?.transportType
    return type.map(UInt32.init(bitPattern:)) == kAudioDeviceTransportTypeBluetooth
  }
}
