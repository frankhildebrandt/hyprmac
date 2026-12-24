import Foundation
import HyprIPC
import Testing

@testable import HyprMacKit

@Test func onlyAnAbsentTestSessionMeansThePersonalInstance() throws {
  let session = UUID()
  #expect(try Paths.session(in: [:]) == nil)
  #expect(try Paths.session(in: ["HYPRMAC_TEST_SESSION": session.uuidString]) == session)
  for typo in ["", "1234", session.uuidString + "0"] {
    let environment = ["HYPRMAC_TEST_SESSION": typo]
    #expect(throws: CommandError.self) { try Paths.session(in: environment) }
    #expect(throws: CommandError.self) { try ToolDiscovery(environment: environment) }
  }
}
