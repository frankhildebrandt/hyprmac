import Foundation
import HyprBrowserApp
import HyprBrowserKit
import JavaScriptCore
import Testing

/// Simulate the DOM boundary only. This does not load a web view or generate user input.
private func linkDocument() throws -> JSContext {
  let context = try #require(JSContext())
  context.evaluateScript(
    """
    const listeners = {};
    function addEventListener(type, handler, capture) {
      if (capture) listeners[type] = handler;
    }
    class HTMLAnchorElement {
      href = "https://work.example/docs?part=2#basics";
      hasAttribute(name) { return name === "href"; }
    }
    class HTMLAreaElement extends HTMLAnchorElement {}
    const link = new HTMLAnchorElement();
    function click(detail, trusted = true, type = "click", button = 0) {
      const event = {
        isTrusted: trusted, defaultPrevented: false, detail, type, button,
        composedPath: () => [{}, link]
      };
      listeners[type]?.(event);
      return event;
    }
    """)
  context.evaluateScript(PinLink.install)
  try #require(context.exception == nil)
  return context
}

private func consume(_ context: JSContext) throws -> String? {
  let result = try #require(context.evaluateScript(PinLink.consume))
  try #require(context.exception == nil)
  return result.isString ? result.toString() : nil
}

@Test(arguments: [0, 1])
func aTrustedClickSuppliesTheExactLinkOnceRegardlessOfClickCount(_ detail: Int) throws {
  let document = try linkDocument()
  document.evaluateScript("click(\(detail))")
  try #require(document.exception == nil)
  #expect(try consume(document) == "https://work.example/docs?part=2#basics")
  #expect(try consume(document) == nil)
}

@Test func aMiddleClickProvidesTheSameOneTimeActivationAsAPrimaryClick() throws {
  let document = try linkDocument()
  document.evaluateScript("click(1, true, 'auxclick', 1)")
  #expect(try consume(document) == "https://work.example/docs?part=2#basics")
  #expect(try consume(document) == nil)
}

@Test(arguments: [
  "click(1, false)", "click(1); click(1, false)", "click(1, false, 'auxclick', 1)",
  "click(1); click(1, true, 'auxclick', 2)",
])
func syntheticAndSecondaryClicksCannotSupplyOrInheritAnActivation(_ script: String) throws {
  let document = try linkDocument()
  document.evaluateScript(script)
  try #require(document.exception == nil)
  #expect(try consume(document) == nil)
}

@Test(arguments: [
  "event.defaultPrevented = true", "event.isTrusted = false",
  "link.href += '&next=secret'", "listeners.pagehide()",
])
func aCancelledOrRetargetedClickLosesItsAuthorityBeforeConsumption(_ change: String) throws {
  let document = try linkDocument()
  document.evaluateScript("const event = click(1); " + change)
  try #require(document.exception == nil)
  #expect(try consume(document) == nil)
  #expect(try consume(document) == nil)
}

@Test(arguments: [Navigation.Target.main, .newWindow])
func aLinkNavigationTypeAloneCannotOpenAnExternalTabFromAPin(_ target: Navigation.Target) throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).selectedTab?.pin)
  let redirect = URL(string: "https://login.example/code?token=private")
  #expect(Navigation.route(redirect, target: target, pin: pin, isLink: true) == .blocked)
}

@Test(arguments: ["filter[state]=open", "family=A|B", "value={x}^2"])
func anActivatedPinLinkMatchesItsPercentEncodedRequest(_ query: String) throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).selectedTab?.pin)
  let href = "https://login.example/list?" + query
  let request = try #require(URL(string: href))
  #expect(
    Navigation.route(request, target: .main, pin: pin, isLink: true, activatedLink: href)
      == .openTab(request.absoluteString))
  #expect(
    Navigation.route(request, target: .main, pin: pin, isLink: true, activatedLink: href + "x")
      == .blocked)
}

@Test(arguments: [
  "https://work.example/forward", "https://login.example/code",
  "login.example/code?token=private", "https://login.example/code?token%3Dprivate",
  "https://login.example/code?token=different", "https://login.example/code?token=private#anchor",
])
func aPinLinkActivationDoesNotAuthorizeADifferentDestination(_ clicked: String) throws {
  var session = BrowserSession()
  let window = session.newWindow()
  let tab = try session.open("work.example", in: window)
  try session.pin(tab, in: window, scope: .window)
  let pin = try #require(try session.window(window).selectedTab?.pin)
  let redirect = URL(string: "https://login.example/code?token=private")
  #expect(
    Navigation.route(redirect, target: .main, pin: pin, isLink: true, activatedLink: clicked)
      == .blocked)
}
