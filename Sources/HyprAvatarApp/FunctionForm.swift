import HyprAvatarControl
import SwiftUI

/// Calls a function of the figure, the room or a prop with values of the user.
struct FunctionForm: View {
  let function: StageFunction
  let stage: StageActions
  let console: Console
  /// What the user has changed since the last call.
  @State private var changes: [String: AddonValue] = [:]

  var body: some View {
    ConsoleSection(title: function.owner) {
      Text(verbatim: function.description).font(.callout).foregroundStyle(Color.holoSoft)
      ForEach(function.parameters.sorted { $0.key < $1.key }, id: \.key) { name, parameter in
        ParameterField(name: name, parameter: parameter, value: value(name, parameter))
      }
      Button(action: call) { Label(function.name, systemImage: "play.fill").lineLimit(1) }
        .buttonStyle(ConsoleButtonStyle())
    }
  }

  private func value(_ name: String, _ parameter: AddonParameter) -> Binding<AddonValue> {
    Binding {
      changes[name] ?? function.values[name] ?? parameter.standard
    } set: {
      changes[name] = $0
    }
  }

  private func call() {
    do { console.send(try function.command(changes)) } catch { console.report(error) }
    changes = [:]
  }
}
