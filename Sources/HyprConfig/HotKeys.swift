import AppKit
import Carbon
import HyprIPC

@MainActor package protocol HotKeyReceiver: AnyObject {
  var keys: HotKeys { get }
  func performCommand(_ args: [String])
}

@MainActor package final class HotKeys {
  package init() {}

  private struct Registration {
    let number: UInt32
    let ref: EventHotKeyRef
  }
  private var registrations: [Shortcut: Registration] = [:]
  private var counter: UInt32 = 0
  private var commands: [UInt32: [String]] = [:]
  private var handler: EventHandlerRef?

  private var onRelease: (([String]) -> Void)?

  package func install(onRelease: (([String]) -> Void)? = nil) throws {
    self.onRelease = onRelease
    let kinds =
      onRelease == nil ? [kEventHotKeyPressed] : [kEventHotKeyPressed, kEventHotKeyReleased]
    let events = kinds.map {
      EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
    }
    let status = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr, id.signature == 0x4859_5052
        else { return OSStatus(eventNotHandledErr) }
        let number = id.id
        let released = GetEventKind(event) == kEventHotKeyReleased
        MainActor.assumeIsolated {
          guard let host = NSApp.delegate as? any HotKeyReceiver,
            let args = host.keys.commands[number]
          else {
            return
          }
          if released { host.keys.onRelease?(args) } else { host.performCommand(args) }
        }
        return noErr
      }, events.count, events, nil, &handler)
    guard status == noErr else { throw CommandError("Cannot install hotkeys") }
  }

  /// Keep old registrations alive until every new shortcut succeeds.
  package func replace(_ bindings: [String: [String]]) throws {
    var next: [Shortcut: Registration] = [:]
    var actions: [UInt32: [String]] = [:]
    do {
      for (key, args) in bindings {
        let shortcut = try Shortcut(key)
        guard next[shortcut] == nil else { throw CommandError("Duplicate shortcut " + key) }
        if let existing = registrations[shortcut] {
          next[shortcut] = existing
          actions[existing.number] = args
          continue
        }
        counter += 1
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x4859_5052, id: counter)
        guard
          RegisterEventHotKey(
            shortcut.key, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr,
          let ref
        else { throw CommandError("Shortcut unavailable: " + key) }
        next[shortcut] = Registration(number: counter, ref: ref)
        actions[counter] = args
      }
    } catch {
      for (key, entry) in next where registrations[key] == nil { UnregisterEventHotKey(entry.ref) }
      throw error
    }
    for (key, entry) in registrations where next[key] == nil { UnregisterEventHotKey(entry.ref) }
    registrations = next
    commands = actions
  }
}
