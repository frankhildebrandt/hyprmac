import Foundation
import HyprVoice
import Testing

@Test @MainActor
func theAccountStoreEncryptsCredentialsForTheOwnerAndRejectsAWrongKeyOrTruncatedFile() throws {
  let directory = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: directory) }
  let file = directory.appending(component: "chat")
  let vault = ChatStorage(file: file, secret: { Data(repeating: 1, count: 32) })
  #expect(try vault.load() == nil)
  #expect(!FileManager.default.fileExists(atPath: file.path))
  let privateWords = "private.account@example.invalid"
  let body = Data((privateWords + String(repeating: "A", count: 6000)).utf8)
  try vault.save(body)
  let encrypted = try Data(contentsOf: file)
  #expect(encrypted.range(of: Data(privateWords.utf8)) == nil)
  #expect(try vault.load() == body)
  let other = ChatStorage(file: file, secret: { Data(repeating: 2, count: 32) })
  #expect(throws: (any Error).self) { try other.load() }
  let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
  #expect(attributes[.posixPermissions] as? Int == 0o600)
  try vault.save(Data("revised".utf8))
  #expect(try vault.load() == Data("revised".utf8))
  try encrypted.dropLast().write(to: file)
  #expect(throws: (any Error).self) { try vault.load() }
}
