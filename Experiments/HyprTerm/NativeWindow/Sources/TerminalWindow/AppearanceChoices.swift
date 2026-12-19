import AppKit

public enum AppearanceChoices {
  @MainActor public static let fonts: [String] = {
    let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
    let families = Set(names.compactMap { NSFont(name: $0, size: 16)?.familyName })
    return families.filter { !$0.hasPrefix(".") && TerminalAppearance.isMonospaced($0) }
      .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
  }()

  public struct ShaderGroup: Sendable {
    public let title: String
    public let effects: [WindowSettings.BackgroundShader]
  }

  public static let shaders = ShaderModule.allCases.map { module in
    ShaderGroup(
      title: module.rawValue.capitalized,
      effects: WindowSettings.BackgroundShader.allCases.filter {
        $0.isEffect && $0.program.module == module
      })
  }
}

extension NSColor {
  package convenience init(terminalRGB: UInt32) {
    self.init(
      displayP3Red: CGFloat(terminalRGB >> 16) / 255,
      green: CGFloat((terminalRGB >> 8) & 255) / 255, blue: CGFloat(terminalRGB & 255) / 255,
      alpha: 1)
  }

  package var terminalHex: String? {
    guard let rgb = usingColorSpace(.displayP3) else { return nil }
    let bytes = [rgb.redComponent, rgb.greenComponent, rgb.blueComponent].map {
      Int((max(0, min(1, $0)) * 255).rounded())
    }
    return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
  }
}
