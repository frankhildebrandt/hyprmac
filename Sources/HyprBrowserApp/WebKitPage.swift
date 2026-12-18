import Foundation
import HyprBrowserControl
import HyprBrowserKit
import HyprIPC
import Observation
import WebKit

@MainActor @Observable final class WebKitPage: NSObject {
  let request: PageRequest
  let view: WKWebView
  let environment: BrowserEnvironment
  let currentPin: () -> BrowserPin?
  let send: (WebKitPage, PageEvent) -> Void
  var failure: BrowserNotice?
  var showPinNotice = false
  var loading = false
  var canGoBack = false
  var canGoForward = false
  @ObservationIgnored private var observations: [NSKeyValueObservation] = []
  @ObservationIgnored var load: PageLoad

  init(
    request: PageRequest, storage: WKWebsiteDataStore, environment: BrowserEnvironment,
    currentPin: @escaping () -> BrowserPin?,
    send: @escaping (WebKitPage, PageEvent) -> Void
  ) {
    self.request = request
    self.currentPin = currentPin
    load = PageLoad(address: request.address)
    self.send = send
    self.environment = environment
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = storage
    PinLink.register(in: configuration)
    view = WKWebView(frame: .zero, configuration: configuration)
    super.init()
    view.navigationDelegate = self
    view.allowsBackForwardNavigationGestures = true
    view.allowsMagnification = true
    observe(\.title)
    observe(\.url)
    observe(\.isLoading)
    observe(\.canGoBack)
    observe(\.canGoForward)
    navigate(request.address)
  }

  func navigate(_ address: String) {
    load.begin(address)
    guard let url = URL(string: address), environment.allows(url) else {
      failure = { text in text("Navigation unavailable in an isolated session.") }
      return
    }
    failure = nil
    view.load(URLRequest(url: url))
  }

  func perform(_ command: BrowserCommand) throws {
    switch command {
    case .back where view.canGoBack: view.goBack()
    case .forward where view.canGoForward: view.goForward()
    case .reload:
      if let address = load.retryAddress(
        current: view.url, failed: failure != nil, pinStart: currentPin()?.start)
      {
        navigate(address)
      } else {
        view.reload()
      }
    case .stop: view.stopLoading()
    default: throw CommandError("Page action unavailable")
    }
  }

  private func observe<T>(_ keyPath: KeyPath<WKWebView, T>) {
    observations.append(
      view.observe(keyPath) { [weak self] _, _ in
        Task { @MainActor in self?.update() }
      })
  }

  func update() {
    loading = view.isLoading
    canGoBack = view.canGoBack
    canGoForward = view.canGoForward
    guard !loading, failure == nil, let url = view.url, url.absoluteString != "about:blank",
      Navigation.route(url, target: .main, pin: currentPin(), source: load.source) == .allow
    else { return }
    if let event = load.observed(address: url.absoluteString, title: view.title ?? "") {
      send(self, event)
    }
  }
}

extension BrowserEnvironment {
  @MainActor func storage(_ workspace: UUID) -> WKWebsiteDataStore {
    persistWebsiteData ? WKWebsiteDataStore(forIdentifier: workspace) : .nonPersistent()
  }
}
