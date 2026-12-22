import HyprBrowserKit
import HyprConfig

package typealias BrowserShortcuts = FocusedKeys

extension FocusedKeys {
  package init(settings: BrowserSettings) throws { try self.init(settings.localBindings) }
}
