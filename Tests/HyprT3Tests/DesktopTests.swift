import Foundation
import HyprT3
import Testing

private func discover(_ origin: String, pid: pid_t = getpid()) async throws -> T3Desktop? {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let data = try JSONSerialization.data(withJSONObject: ["origin": origin, "pid": pid])
  try data.write(to: file)
  return await T3Desktop.discover(runtimeFile: file)
}

@Test func discoversTheRunningDesktopWithoutSigningIn() async throws {
  let server = try await Fixture()
  let desktop = try #require(await discover(server.origin))
  #expect(desktop.environmentID == "env")
  #expect(desktop.endpoint.absoluteString == server.origin + "/mcp")
  #expect(server.issued.withLock { $0 } == 0)
}

@Test func desktopIdentityIncludesTheExactEnvironmentBytes() throws {
  let origin = "http://127.0.0.1:62134"
  let first = try #require(T3Desktop(origin: origin, environmentID: "é", pid: 123))
  let second = try #require(T3Desktop(origin: origin, environmentID: "e\u{301}", pid: 123))
  #expect(first != second)
}

@Test(arguments: [-1, 0, pid_t.max])
func rejectsStaleRuntimeBeforeContactingAReusedPort(_ pid: pid_t) async throws {
  let server = try await Fixture()
  #expect(try await discover(server.origin, pid: pid) == nil)
  #expect(server.calls.withLock { $0.isEmpty })
}

@Test(arguments: [
  "http://127.0.0.1", "http://127.0.0.1:0", "http://127.0.0.1:65536",
  "http://127.0.0.1:+80", "http://127.0.0.1:080", "http://127.0.0.1:80/",
  "http://127.0.0.1:80/path", "http://127.0.0.1:80?", "http://127.0.0.1:80#",
  "http://name:pass@127.0.0.1:80", "http://@127.0.0.1:80", "http://127.0.0.1:80@host",
  "http://127.0.0.1.example:80", "https://127.0.0.1:80", "http://localhost.example:80",
  "http://127.1:80", "http://2130706433:80", "http://%31%32%37.0.0.1:80",
  "http://0.0.0.0:80", "http://[::]:80", "http://[::1]:80#token", "http://[::1]:80\n",
])
func rejectsAmbiguousOrNonlocalDesktopOrigins(_ origin: String) {
  #expect(T3Desktop(origin: origin, environmentID: "env", pid: getpid()) == nil)
}

@Test(arguments: ["symlink", "oversize", "writable"])
func discoveryRequiresASmallTrustedRegularFile(_ kind: String) async throws {
  let server = try await Fixture()
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  let link = file.appendingPathExtension("link")
  defer {
    try? FileManager.default.removeItem(at: link)
    try? FileManager.default.removeItem(at: file)
  }
  var data = try JSONSerialization.data(withJSONObject: ["origin": server.origin, "pid": getpid()])
  if kind == "oversize" { data.append(Data(repeating: 32, count: 16_384)) }
  try data.write(to: file)
  if kind == "writable" { try #require(chmod(file.path, 0o666) == 0) }
  try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
  #expect(await T3Desktop.discover(runtimeFile: kind == "symlink" ? link : file) == nil)
  #expect(server.calls.withLock { $0.isEmpty })
}

@Test func discardsTheOldDesktopWhenItsPortChangesDuringDiscovery() async throws {
  let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  defer { try? FileManager.default.removeItem(at: file) }
  let next = try await Fixture()
  let first = try await Fixture(environment: {
    let data = try JSONSerialization.data(withJSONObject: ["origin": next.origin, "pid": getpid()])
    try data.write(to: file)
    return ["environmentId": "env", "serverVersion": "1.2.3"]
  })
  let data = try JSONSerialization.data(withJSONObject: ["origin": first.origin, "pid": getpid()])
  try data.write(to: file)
  #expect(await T3Desktop.discover(runtimeFile: file) == nil)
  #expect(await T3Desktop.discover(runtimeFile: file)?.origin.absoluteString == next.origin)
  #expect(first.calls.withLock { $0 } == ["environment"])
}

@Test(arguments: [
  ("", "1.0"), ("  ", "1.0"), ("env\n", "1.0"), ("../env", "1.0"),
  ("env", ""), ("env", " "), ("env", "1\n2"), ("env", String(repeating: "1", count: 300)),
])
func rejectsInvalidPublicEnvironmentMetadata(id: String, version: String) async throws {
  let server = try await Fixture(environment: {
    ["environmentId": id, "serverVersion": version]
  })
  #expect(try await discover(server.origin) == nil)
  #expect(server.calls.withLock { $0 } == ["environment"])
}

@Test(arguments: [
  Fixture.Failure.redirect, .nonJSON, .partialEnvironment, .largeEnvironment, .slowEnvironment,
])
func discoveryRequiresASingleSmallPromptJSONResponse(_ failure: Fixture.Failure) async throws {
  let server = try await Fixture(failure: failure)
  let deadline = ContinuousClock.now + .seconds(3)
  #expect(try await discover(server.origin) == nil)
  #expect(ContinuousClock.now < deadline)
  #expect(server.calls.withLock { $0 } == ["environment"])
}
