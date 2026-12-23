import Foundation
import Testing

@testable import HyprMacKit

private func entry(
  _ kind: LauncherEntry.Kind, _ title: String, _ subtitle: String = "", _ command: String? = nil
) -> LauncherEntry {
  LauncherEntry(kind: kind, title: title, subtitle: subtitle, steps: [[command ?? title]])
}

@MainActor struct LauncherSearchTests {
  private let search = LauncherSearch()

  private func titles(_ query: String) -> [String] {
    search.query = query
    return search.matches.map(\.title)
  }

  @Test func theEmptySearchOffersWindowsAndNamedActionsOnly() {
    search.entries = [
      entry(.app, "Mail"), entry(.action, "Morning"), entry(.window, "Inbox"),
      entry(.shortcut, "window.swap"), entry(.workspace, "Workspace 1"), entry(.tab, "Swift"),
    ]
    #expect(titles("  ") == ["Inbox", "Morning"])
  }

  @Test func everyWordMayMatchTheTitleOrTheAppInAnyCaseAndWithoutAccents() {
    search.entries = [
      entry(.window, "Büro.md", "Zed"), entry(.window, "Notes.md", "Zed"),
      entry(.app, "Zed", "App"),
    ]
    #expect(titles(" ZED  buro ") == ["Büro.md"])
    #expect(titles("nothing").isEmpty)
    #expect(search.selection == nil)
  }

  @Test func theBeginningOfANameWinsBeforeLaterWordsAndPartsOfWords() {
    search.entries = [
      entry(.window, "Hotmail", "Browser"), entry(.window, "All mail", "Browser"),
      entry(.app, "Mail", "App"), entry(.window, "Inbox", "Mail"),
    ]
    #expect(titles("mail") == ["Inbox", "Mail", "All mail", "Hotmail"])
  }

  @Test func aTranslatedAppIsAlsoFoundByItsFileName() {
    search.entries = [
      entry(.app, "Local Calculators"),
      LauncherEntry(kind: .app, title: "Rechner", alias: "Calculator", steps: [["app.open"]]),
    ]
    #expect(titles("calc") == ["Rechner", "Local Calculators"])
    #expect(titles("rech") == ["Rechner"])
  }

  @Test func theSelectionWrapsAndStaysOnItsEntryWhileResultsArrive() {
    let a = entry(.window, "A")
    let b = entry(.window, "B")
    search.entries = [a, b]
    #expect(search.selection == a.id)
    search.move(by: -1)
    #expect(search.selection == b.id)
    search.entries = [a, entry(.window, "New"), b]
    #expect(search.selection == b.id)
    search.move(by: 1)
    #expect(search.selection == a.id)
    search.entries = [b]
    #expect(search.selection == b.id)
    search.query = "b"
    #expect(search.selected == b)
  }

  @Test func theWebComesLastAndOnlyWithARunningBrowser() {
    search.entries = [entry(.app, "Swift Playground")]
    #expect(titles("swift") == ["Swift Playground"])
    search.browserWindow = "ID"
    search.query = " swift testing "
    #expect(search.matches.map(\.kind) == [.web])
    #expect(
      search.selected?.steps == [
        ["browser.location.open", "ID", "new", "swift testing"], ["browser.window.activate", "ID"],
      ])
    #expect(titles("swift") == ["Swift Playground", "swift"])
    #expect(titles(" ").isEmpty)
  }
}
