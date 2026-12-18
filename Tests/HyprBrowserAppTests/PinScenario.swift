#if DEBUG
  enum PinScenario: String, CaseIterable {
    case link, blank, enter, query, middle, fragment
    case enterBlank = "enter-blank"
    case emptyFragment = "empty-fragment"
    case redirect, post, automatic, popup, replay, rewrite

    var input: PinTestPanel.Input? {
      switch self {
      case .automatic, .popup: nil
      case .enter, .enterBlank: .enter
      case .middle: .middle
      default: .primary
      }
    }

    var opensTab: Bool { [.link, .blank, .enter, .enterBlank, .query, .middle].contains(self) }
    var redirects: Bool { self == .redirect || self == .post }
    var destination: String {
      self == .query ? "query?filter%5Bstate%5D=A%7CB" : rawValue
    }
    var anchor: String? {
      switch self {
      case .fragment: "#usage"
      case .emptyFragment: "#"
      default: nil
      }
    }

    var evidence: String {
      switch self {
      case .link, .blank, .query, .fragment, .emptyFragment, .redirect, .post: "trusted-mouse"
      case .middle: "trusted-middle"
      case .enter, .enterBlank: "trusted-enter"
      case .automatic, .popup: "attempted"
      case .replay: "replayed"
      case .rewrite: "rewritten"
      }
    }
  }
#endif
