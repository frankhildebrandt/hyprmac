import SwiftUI

/// The whole console: two columns in a wide window, one in a narrow one.
struct ConsoleView: View {
  let console: Console
  /// Wide enough for two columns.
  private static let wide = 700.0

  var body: some View {
    if let stage = console.stage {
      GeometryReader { space in
        ScrollView {
          columns(space.size.width >= Self.wide) {
            VStack(spacing: 12) { presenting(stage) }
            VStack(spacing: 12) { directing(stage) }
          }
          .padding(14)
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) { problem }
      .background { HolodeckWall().ignoresSafeArea() }
      .foregroundStyle(Color.holoInk)
      .tint(.holoLine)
    }
  }

  private func columns(_ isWide: Bool, @ViewBuilder _ content: () -> some View) -> some View {
    let layout =
      isWide
      ? AnyLayout(HStackLayout(alignment: .top, spacing: 12))
      : AnyLayout(VStackLayout(spacing: 12))
    return layout { content() }
  }

  /// What the presenter needs during a talk.
  @ViewBuilder private func presenting(_ stage: StageActions) -> some View {
    TalkPanel(console: console, stage: stage)
    SpeechPanel(console: console, stage: stage)
    grid("Gestures", stage.gestures, stage)
    grid("Mood", stage.moods, stage)
    grid("Effects", stage.effects, stage)
  }

  @ViewBuilder private func directing(_ stage: StageActions) -> some View {
    ConsoleSection(title: stage.text("Stage")) {
      FloorPlanView(plan: FloorPlan(stage), send: console.send)
      ActionGrid(actions: stage.directions, perform: console.perform)
    }
    grid("Light", stage.lights, stage)
    grid("Camera", stage.cameras, stage)
    if !stage.props.isEmpty { grid("Props", stage.props, stage) }
    ForEach(stage.functions) { FunctionForm(function: $0, stage: stage, console: console) }
    if stage.figures.count > 1 { grid("Appearance", stage.figures, stage) }
    if stage.rooms.count > 1 { grid("Room", stage.rooms, stage) }
    ConsoleSection(title: stage.text("Scene")) {
      ActionGrid(
        actions: [stage.setPhoto, stage.removePhoto, stage.resetScene], perform: console.perform)
    }
  }

  private func grid(_ title: String, _ actions: [StageAction], _ stage: StageActions) -> some View {
    ConsoleSection(title: stage.text(title)) {
      ActionGrid(actions: actions, perform: console.perform)
    }
  }

  @ViewBuilder private var problem: some View {
    if let problem = console.problem {
      Label(problem, systemImage: "exclamationmark.triangle.fill")
        .font(.callout).foregroundStyle(Color.holoError).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 9).background(.holoGlass)
    }
  }
}
