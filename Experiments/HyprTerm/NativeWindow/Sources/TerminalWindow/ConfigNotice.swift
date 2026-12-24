/// Every new window reads the configuration again. Show each error once until it is gone.
public struct ConfigNotice {
  private var shown: String?

  public init() {}

  public mutating func next(_ error: String?) -> String? {
    defer { shown = error }
    return error == shown ? nil : error
  }
}
