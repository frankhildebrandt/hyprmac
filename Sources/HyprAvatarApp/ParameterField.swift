import HyprAvatarControl
import SwiftUI

/// The control that fits the declaration of a parameter.
struct ParameterField: View {
  let name: String
  let parameter: AddonParameter
  @Binding var value: AddonValue

  var body: some View {
    HStack {
      Text(verbatim: name).font(.callout)
      Spacer(minLength: 12)
      HStack { control }.labelsHidden().frame(maxWidth: 240, alignment: .trailing)
    }
    .help(parameter.description ?? "")
  }

  @ViewBuilder private var control: some View {
    switch (parameter.kind, parameter.choices, parameter.range) {
    case (.boolean, _, _): Toggle(name, isOn: isOn).toggleStyle(.switch)
    case (.string, let choices?, _):
      Picker(name, selection: text) {
        ForEach(choices, id: \.self) { Text(verbatim: $0).tag($0) }
      }
    case (.string, nil, _): TextField(name, text: text).textFieldStyle(.roundedBorder)
    case (_, _, let range?):
      Slider(value: number, in: range)
      Text(verbatim: number.wrappedValue.formatted(.number.precision(.fractionLength(0...2))))
        .font(.callout).monospacedDigit().frame(width: 48, alignment: .trailing)
    case (_, _, nil):
      TextField(name, value: number, format: .number).textFieldStyle(.roundedBorder)
    }
  }

  private var isOn: Binding<Bool> {
    Binding {
      value == .bool(true)
    } set: {
      value = .bool($0)
    }
  }

  private var text: Binding<String> {
    Binding {
      if case .text(let text) = value { text } else { "" }
    } set: {
      value = .text($0)
    }
  }

  private var number: Binding<Double> {
    Binding {
      if case .number(let number) = value { number } else { 0 }
    } set: {
      value = .number(parameter.kind == .integer ? $0.rounded() : $0)
    }
  }
}

extension AddonParameter {
  /// Missing if the number has no lower or upper limit.
  fileprivate var range: ClosedRange<Double>? {
    let isOpen = minimum == -.greatestFiniteMagnitude || maximum == .greatestFiniteMagnitude
    return isOpen || minimum >= maximum ? nil : minimum...maximum
  }
}
