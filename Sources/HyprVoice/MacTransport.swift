import Foundation

/// MediaRemote is private. Resolve only the three functions needed for the Mac transport.
/// The framework must stay loaded while the system owns pending reply blocks.
extension MediaTransport {
  private typealias ReadPID =
    @convention(c) (
      DispatchQueue, @escaping @convention(block) (Int32) -> Void
    ) -> Void
  private typealias ReadState =
    @convention(c) (
      DispatchQueue, @escaping @convention(block) (UInt32) -> Void
    ) -> Void
  private typealias Send = @convention(c) (UInt32, CFDictionary?) -> Bool

  static let system: MediaTransport? = {
    guard
      let library = dlopen(
        "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
        RTLD_LAZY | RTLD_LOCAL)
    else { return nil }
    return MediaTransport(macSymbol: { dlsym(library, $0) })
  }()

  package init?(macSymbol: (String) -> UnsafeMutableRawPointer?) {
    guard let pid = macSymbol("MRMediaRemoteGetNowPlayingApplicationPID"),
      let state = macSymbol("MRMediaRemoteGetNowPlayingApplicationPlaybackState"),
      let command = macSymbol("MRMediaRemoteSendCommand")
    else { return nil }

    let readPID = unsafeBitCast(pid, to: ReadPID.self)
    let readState = unsafeBitCast(state, to: ReadState.self)
    let send = unsafeBitCast(command, to: Send.self)
    let queue = DispatchQueue(label: "HyprVoice.transport")
    self.init(
      pid: { reply in readPID(queue, reply) },
      state: { reply in readState(queue, reply) },
      send: { send($0, nil) })
  }
}
