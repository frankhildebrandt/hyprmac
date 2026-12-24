import SwiftUI

extension View {
  public func quickPickerSurface() -> some View {
    self
      .frame(maxWidth: 620)
      .background(.regularMaterial, in: .rect(cornerRadius: 18))
      .overlay { RoundedRectangle(cornerRadius: 18).stroke(.primary.opacity(0.12)) }
      .shadow(color: .black.opacity(0.23), radius: 24, y: 10)
  }
}

/// One result of a palette. The keyboard selection is also visible to assistive technology.
public struct PickerRow: View {
  private let icon: String
  private let image: NSImage?
  private let title: String
  private let subtitle: String
  private let action: String?
  private let selected: Bool
  private let choose: () -> Void

  /// An app image replaces the symbol.
  public init(
    icon: String, image: NSImage? = nil, title: String, subtitle: String, action: String?,
    selected: Bool, choose: @escaping () -> Void
  ) {
    self.icon = icon
    self.image = image
    self.title = title
    self.subtitle = subtitle
    self.action = action
    self.selected = selected
    self.choose = choose
  }

  public var body: some View {
    Button(action: choose) { label }
      .buttonStyle(.plain)
      .accessibilityAddTraits(selected ? .isSelected : [])
  }

  private var label: some View {
    HStack(spacing: 12) {
      if let image {
        Image(nsImage: image).resizable().frame(width: 20, height: 20)
      } else {
        Image(systemName: icon).foregroundStyle(Color.accentColor).frame(width: 20)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(title).fontWeight(.medium)
        Text(subtitle).font(.caption).foregroundStyle(.secondary)
      }
      .lineLimit(1)
      Spacer(minLength: 4)
      if let action {
        Text(action).font(.caption).foregroundStyle(.secondary)
      }
      if selected { Image(systemName: "return").foregroundStyle(.secondary) }
    }
    .padding(.horizontal, 12)
    .frame(height: 48)
    .background(Color.accentColor.opacity(selected ? 0.16 : 0), in: .rect(cornerRadius: 11))
    .contentShape(Rectangle())
  }
}
