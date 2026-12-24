import Foundation

/// hyprmacctl runs without a bundle, so it carries the file that also sets the version of the app.
enum AppVersion {
  static let current: String = {
    let settings = String(decoding: PackageResources.Version_xcconfig, as: UTF8.self)
    return settings.firstMatch(of: /MARKETING_VERSION = (\S+)/).map { String($0.1) } ?? "unknown"
  }()
}
