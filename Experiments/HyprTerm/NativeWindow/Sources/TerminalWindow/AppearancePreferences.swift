import Combine
import Foundation
import HyprIPC

/// Each terminal process owns its draft. Only an explicit save writes future defaults.
@MainActor public final class AppearancePreferences: ObservableObject {
  private static let key = "HyprTerm.Appearance"
  private let defaults: UserDefaults
  private let launch: TerminalAppearance
  private var overrides: [String: String] = [:]
  @Published public private(set) var saved = false
  @Published public private(set) var value: TerminalAppearance
  public var changed: ((TerminalAppearance) -> Void)?
  @Published public var resolvedShader: WindowSettings.BackgroundShader = .none
  public var preview: TerminalAppearance {
    var sample = value
    if sample.shader == .random { sample.shader = resolvedShader }
    return sample
  }

  public init(launch: TerminalAppearance, defaults: UserDefaults = .standard) {
    self.launch = launch
    self.defaults = defaults
    value = launch
    restore()
  }

  public func perform(_ command: TerminalViewCommand, open: (AppearanceSection) -> Void) throws {
    switch command {
    case .open(let section): open(section)
    case .set(let key, let input): try set(key, to: input)
    case .shader(let name, let parameter, let number): try tune(name, parameter, number)
    case .save: save()
    case .restore: restore()
    case .reset: reset()
    }
  }

  public func set(_ key: TerminalViewCommand.Key, to input: String) throws {
    var next = value
    try next.set(key, to: input)
    var inherited = launch
    try inherited.set(key, to: input)
    overrides[key.rawValue] = inherited == launch ? nil : input
    update(next)
  }

  func tune(_ name: String, _ parameter: String, _ number: Double) throws {
    var next = value
    guard let (shader, knob) = next.controls.set(name, parameter: parameter, to: number) else {
      throw CommandError("Invalid HyprTerm shader parameter or value")
    }
    let inherited = launch.controls.value(for: shader, parameter: knob)
    overrides["shader.\(name).\(parameter)"] = number == inherited ? nil : String(number)
    update(next)
  }

  public func save() {
    if overrides.isEmpty {
      defaults.removeObject(forKey: Self.key)
    } else {
      defaults.set(overrides, forKey: Self.key)
    }
    saved = true
  }

  public func reset() {
    overrides.removeAll()
    update(launch)
  }

  public func restore() {
    var next = launch
    overrides.removeAll()
    for (name, raw) in defaults.dictionary(forKey: Self.key) ?? [:] {
      guard let input = raw as? String else { continue }
      if let key = TerminalViewCommand.Key(rawValue: name) {
        guard (try? next.set(key, to: input)) != nil else { continue }
      } else {
        let path = name.components(separatedBy: ".")
        guard path.count == 3, path.first == "shader", let number = Double(input),
          next.controls.set(path[1], parameter: path[2], to: number) != nil
        else { continue }
      }
      overrides[name] = input
    }
    update(next)
  }

  private func update(_ next: TerminalAppearance) {
    saved = false
    guard next != value else { return }
    value = next
    changed?(value)
  }
}
