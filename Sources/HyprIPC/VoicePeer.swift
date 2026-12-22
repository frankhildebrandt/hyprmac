import Darwin
import Foundation
import Security

/// Only a hardened, same-team companion can use the dictation channel. Never trust a
/// claimed bundle identifier, a socket name or a PID that could have been reused.
package enum VoicePeer: String, Sendable {
  case desktop = "de.frankhildebrandt.HyprMac"
  case voice = "de.frankhildebrandt.HyprVoice"

  package static func process(_ fd: Int32) -> SecCode? {
    var token = audit_token_t()
    var size = socklen_t(MemoryLayout.size(ofValue: token))
    guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0,
      size == MemoryLayout.size(ofValue: token)
    else { return nil }
    let bytes = withUnsafeBytes(of: token) { Data($0) }
    let attributes = [kSecGuestAttributeAudit as String: bytes] as CFDictionary
    var code: SecCode?
    guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess else {
      return nil
    }
    return code
  }

  package func accepts(_ fd: Int32) -> Bool {
    guard let peer = Self.process(fd), let team = Self.team,
      let flags = Self.info(peer)?[kSecCodeInfoFlags as String] as? UInt32,
      SecCodeSignatureFlags(rawValue: flags).contains(.runtime),
      let requirement = requirement(team: team)
    else { return false }
    return SecCodeCheckValidity(peer, [], requirement) == errSecSuccess
  }

  package func requirement(team: String) -> SecRequirement? {
    guard team.wholeMatch(of: /[A-Z0-9]{10}/) != nil else { return nil }
    let rule = """
      anchor apple generic and identifier "\(rawValue)" and certificate leaf[subject.OU] = "\(team)"
      and ! (entitlement["com.apple.security.get-task-allow"] exists)
      """
    var requirement: SecRequirement?
    guard SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess
    else { return nil }
    return requirement
  }

  private static let team: String? = {
    var code: SecCode?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
      let team = info(code)?[kSecCodeInfoTeamIdentifier as String] as? String
    else { return nil }
    return team
  }()

  private static func info(_ code: SecCode) -> [String: Any]? {
    var signed: SecStaticCode?
    var result: CFDictionary?
    guard SecCodeCopyStaticCode(code, [], &signed) == errSecSuccess, let signed,
      SecCodeCopySigningInformation(signed, SecCSFlags(rawValue: kSecCSSigningInformation), &result)
        == errSecSuccess
    else { return nil }
    return result as? [String: Any]
  }
}
