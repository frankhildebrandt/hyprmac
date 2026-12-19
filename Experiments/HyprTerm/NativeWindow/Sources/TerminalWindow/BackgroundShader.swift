extension WindowSettings {
  public enum BackgroundShader: String, CaseIterable, Sendable {
    case none
    case random
    case hotPinkClouds = "hot-pink-clouds"
    case turquoiseClouds = "turquoise-clouds"
    case violetClouds = "violet-clouds"
    case blueClouds = "blue-clouds"
    case greenClouds = "green-clouds"
    case amberClouds = "amber-clouds"
    case redClouds = "red-clouds"

    public var isEffect: Bool { self != .none && self != .random }
  }
}
