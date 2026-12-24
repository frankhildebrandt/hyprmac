import HyprWindowing
import SwiftUI

struct LocationField: View {
  let scene: BrowserScene
  let entry: LocationEntry

  var body: some View {
    PickerField(
      input: entry.input, placeholder: scene.text("Enter an address or search"),
      label: scene.text("Address or Search"),
      change: { input in
        if scene.location?.id == entry.id { scene.location?.input = input }
      },
      perform: { command in
        guard scene.location?.id == entry.id else { return false }
        switch command {
        case .move(let step): scene.moveLocation(by: step)
        case .cancel: scene.showLocation(nil)
        case .submit: scene.submitLocation()
        }
        return true
      })
  }
}
