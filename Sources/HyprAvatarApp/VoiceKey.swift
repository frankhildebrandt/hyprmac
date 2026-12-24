/// What the app knows about the key of a service. Without an entry there is no key.
package enum VoiceKey: Equatable, Sendable {
  case known(String)
  /// macOS still asks the user whether the app may read it.
  case requested
  /// A key is stored, but for this reason the app cannot use it.
  case unreadable(String)
}
