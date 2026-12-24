extension String {
  /// An exact app bundle ID. Wildcards are not allowed.
  package var isBundleID: Bool { wholeMatch(of: /[a-zA-Z0-9._-]{1,256}/) != nil }
}
