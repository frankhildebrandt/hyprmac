import Foundation
import HyprBrowserApp
import Testing

@Test func aFragmentOnlyJumpMayReuseTheCommittedDocumentWithoutANewLoad() {
  let home = "https://work.example/manual?lang=en"
  let section = home + "#usage"
  var load = PageLoad(address: home)
  _ = load.committed(address: home, title: "Manual")
  load.begin(section)
  #expect(!load.canPin(section, displayed: URL(string: section)))
  #expect(load.observed(address: home + "#other", title: "Other") == nil)
  #expect(
    load.observed(address: section, title: "Usage") == .changed(address: section, title: "Usage"))
  #expect(load.canPin(section, displayed: URL(string: section)))
  let other = "https://work.example/manual?lang=de#usage"
  load.begin(other)
  #expect(load.observed(address: other, title: "Not yet") == nil)
}

@Test(arguments: ["#usage", "#"])
func aRepeatedFragmentJumpKeepsTheDocumentAvailable(_ fragment: String) {
  let section = "https://work.example/manual" + fragment
  let next = "https://work.example/next"
  var load = PageLoad(address: section)
  _ = load.committed(address: section, title: "Manual")
  load.begin(section)
  #expect(load.canPin(section, displayed: URL(string: section)))
  #expect(load.observed(address: next, title: "Next") == .changed(address: next, title: "Next"))
}

@Test func instantBackOnlyRestoresTheApprovedHistoryEntryUnlessARealLoadStarts() {
  let home = "https://work.example/dashboard"
  let previous = "https://docs.example/manual"
  var load = PageLoad(address: home)
  _ = load.committed(address: home, title: "Work")
  load.begin(previous, restoring: true)
  #expect(!load.canPin(home, displayed: URL(string: home)))
  #expect(load.observed(address: previous + "?secret", title: "Other") == nil)
  #expect(
    load.observed(address: previous, title: "Help") == .changed(address: previous, title: "Help"))
  #expect(load.canPin(previous, displayed: URL(string: previous)))
  load.begin(home, restoring: true)
  load.started(NSObject())
  #expect(load.observed(address: home, title: "Loading") == nil)
  #expect(!load.canPin(home, displayed: URL(string: home)))
  #expect(load.committed(address: home, title: "Work") == .changed(address: home, title: "Work"))
}

@Test func aRealReloadOfTheSameFragmentStillNeedsANewCommit() {
  let section = "https://work.example/manual#usage"
  var load = PageLoad(address: section)
  _ = load.committed(address: section, title: "Manual")
  load.begin(section)
  load.started(NSObject())
  #expect(!load.canPin(section, displayed: URL(string: section)))
  #expect(load.observed(address: section, title: "Loading") == nil)
  _ = load.committed(address: section, title: "Updated")
  #expect(load.canPin(section, displayed: URL(string: section)))
}
