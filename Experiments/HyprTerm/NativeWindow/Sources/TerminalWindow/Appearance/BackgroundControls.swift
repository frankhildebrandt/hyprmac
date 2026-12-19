import HyprIPC
import SwiftUI

extension AppearanceSettings {
  @ViewBuilder var backgroundControls: some View {
    let shader = look.shader
    LabeledContent(settings.text("Shader")) {
      Menu(settings.text(shader.title)) {
        choice(.none)
        choice(.random)
        Divider()
        ForEach(AppearanceChoices.shaders, id: \.title) { group in
          Menu(settings.text(group.title)) {
            ForEach(group.effects, id: \.self) { effect in choice(effect) }
          }
        }
      }
      .frame(maxWidth: 250)
      .help(shader.rawValue)
    }

    slider("Background opacity", value: look.opacity, percent: true) {
      perform(.set(.opacity, String($0)))
    }
    if shader != .none {
      slider("Shader opacity", value: look.shaderOpacity, percent: true) {
        perform(.set(.shaderOpacity, String($0)))
      }
    }

    if shader == .random {
      Text(settings.text("Choose a new effect once per window and project."))
        .font(.callout).foregroundStyle(.secondary)
    } else if shader.isEffect {
      Divider()
      ForEach(shader.parameters, id: \.name) { parameter in
        let amount = look.controls.value(for: shader, parameter: parameter)
        slider(parameter.title, value: amount, range: parameter.range) {
          perform(.shader(shader.rawValue, parameter.name, $0))
        }
        .help(parameter.name)
      }
    }
    Text(settings.text("Project settings take precedence."))
      .font(.callout).foregroundStyle(.secondary)
  }

  private func choice(_ shader: WindowSettings.BackgroundShader) -> some View {
    Button {
      perform(.set(.shader, shader.rawValue))
    } label: {
      if look.shader == shader {
        Label(settings.text(shader.title), systemImage: "checkmark")
      } else {
        Text(settings.text(shader.title))
      }
    }
  }

  private func slider(
    _ key: String, value: Double, range: ClosedRange<Double> = 0...1, percent: Bool = false,
    set: @escaping @MainActor @Sendable (Double) -> Void
  ) -> some View {
    let label = settings.text(key)
    let number =
      percent
      ? value.formatted(.percent.precision(.fractionLength(0...1)))
      : value.formatted(.number.precision(.fractionLength(0...3)))
    return HStack(spacing: 10) {
      Text(label).frame(width: 184, alignment: .leading)
      Slider(value: Binding(get: { value }, set: set), in: range) { Text(label) }
        .labelsHidden()
        .accessibilityValue(number)
      Text(number).monospacedDigit().foregroundStyle(.secondary)
        .frame(width: 66, alignment: .trailing)
    }
  }
}

extension WindowSettings.BackgroundShader {
  var title: String { rawValue.replacingOccurrences(of: "-", with: " ").capitalized }
}

extension ShaderParameter {
  var title: String { name.replacingOccurrences(of: "_", with: " ").capitalized }
}
