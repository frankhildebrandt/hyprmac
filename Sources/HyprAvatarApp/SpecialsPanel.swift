import SwiftUI

/// The buttons that a figure, a room or a prop brings along. Functions with more values are folded away.
struct SpecialsPanel: View {
  let specials: StageSpecials
  let stage: StageActions
  let console: Console
  @State private var isOpen = false

  var body: some View {
    ConsoleSection(title: specials.owner) {
      ForEach(specials.groups) { group in
        if let title = group.title {
          Text(verbatim: title).font(.callout).foregroundStyle(Color.holoSoft)
        }
        ActionGrid(actions: group.actions, perform: console.perform)
      }
      if !specials.forms.isEmpty {
        DisclosureGroup(isExpanded: $isOpen) {
          VStack(alignment: .leading, spacing: 16) {
            ForEach(specials.forms) { FunctionForm(function: $0, console: console) }
          }
          .padding(.top, 8)
        } label: {
          Text(verbatim: stage.text("Fine Adjustment")).font(.callout)
        }
      }
    }
  }
}
