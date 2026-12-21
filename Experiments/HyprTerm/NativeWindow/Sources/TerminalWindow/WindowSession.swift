import Foundation
import HyprIPC
import VTSession

/// PTY, both terminal states and GPU work share one ordered queue off the main actor.
public actor WindowSession {
  public enum Event: Sendable { case stopped, launchFailed, inputOverflow, failed }

  private nonisolated let queue = DispatchSerialQueue(
    label: "HyprTerm.session", qos: .userInitiated, autoreleaseFrequency: .workItem)
  public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

  /// The raw waitpid status is available only after the child has been reaped.
  public private(set) var waitStatus: Int32?
  public var foregroundProgram: String {
    session?.foregroundProgram ?? URL(filePath: program.executable).lastPathComponent
  }
  public var workingDirectory: URL? { phase == .running ? session?.workingDirectory : nil }

  private let program: PTYProgram
  private let transparentBackground: Bool
  private var appearance: TerminalAppearance
  private let display: @Sendable (WindowFrame) throws -> Void
  private let event: @Sendable (Event) -> Void
  private var session: PTYSession?
  private var frame: WindowFrame?
  private var pendingFrame: WindowFrame?
  private enum RedrawDelay: Int {
    case resize = 16
    case synchronizedOutput = 250
  }
  private var renderTimeout: (delay: RedrawDelay, timer: DispatchSourceTimer)?
  private var visible = true
  private var motion = WheelMotion()
  private var reader: DispatchSourceRead?
  private var writer: DispatchSourceWrite?
  private let sources = DispatchGroup()
  private enum Phase { case running, failed, stopping }
  private var phase = Phase.running

  public init(
    program: PTYProgram, transparentBackground: Bool = false,
    appearance: TerminalAppearance = TerminalAppearance(),
    display: @escaping @Sendable (WindowFrame) throws -> Void,
    event: @escaping @Sendable (Event) -> Void
  ) {
    self.program = program
    self.appearance = appearance
    self.transparentBackground = transparentBackground
    self.display = display
    self.event = event
  }

  /// Enqueue input and geometry synchronously to preserve AppKit event order.
  private nonisolated func submit(_ work: @escaping Work) {
    queue.async { self.assumeIsolated { $0.perform(work) } }
  }

  private typealias Work = @Sendable (isolated WindowSession) throws -> Void

  private func perform(_ work: Work) {
    guard phase == .running else { return }
    do {
      try work(self)
      armWriter()
    } catch Failure.closed {
      finishChild()
    } catch is PTYWrites.Overflow {
      fail(.inputOverflow)
    } catch {
      fail()
    }
  }

  public nonisolated func resize(width: Int, height: Int, scale: Double) {
    submit { try $0.fit(width: width, height: height, scale: scale) }
  }

  /// Preserve the live PTY and terminal buffers across font and palette changes.
  public nonisolated func apply(_ appearance: TerminalAppearance) {
    submit { window in
      let previous = window.appearance
      window.appearance = appearance
      guard let frame = window.pendingFrame ?? window.frame, let session = window.session else {
        return
      }
      let colorsChanged =
        previous.foregroundColor != appearance.foregroundColor
        || previous.backgroundColor != appearance.backgroundColor
        || previous.cursorColor != appearance.cursorColor
      if colorsChanged { try session.setColors(appearance) }
      guard colorsChanged || !frame.surface.matches(appearance) else { return }
      try window.fit(width: frame.grid.width, height: frame.grid.height, scale: frame.surface.scale)
    }
  }

  public nonisolated func send(_ input: TerminalInput) {
    submit { window in
      try window.session?.send(input)
      try window.resumeOutput()
    }
  }

  func link(at point: CGPoint) -> TerminalLink? {
    guard visible, phase == .running, let frame else { return nil }
    return try? frame.grid.link(x: point.x, y: point.y, in: frame.terminal)
  }

  public var selectedText: String? { try? frame?.terminal.selectedText() }

  nonisolated func pointer(_ gesture: PointerGesture) {
    submit { window in
      guard let session = window.session, let frame = window.frame else { return }
      let changed = try session.pointer(gesture, grid: frame.grid)
      if changed { try window.redraw() }
    }
  }

  nonisolated func paste(
    _ text: String, confirmed: Bool,
    warning: @MainActor @Sendable @escaping (TerminalEditor.Warning) -> Void
  ) {
    submit { window in
      guard let session = window.session else { return }
      switch try session.paste(text, confirmed: confirmed) {
      case .sent: try window.resumeOutput()
      case .tooLarge: DispatchQueue.main.async { warning(.tooLarge) }
      case .confirmationRequired: DispatchQueue.main.async { warning(.confirm(text)) }
      }
    }
  }

  private func resumeOutput() throws {
    guard let frame else { return }
    let cleared = try frame.terminal.clearSelection()
    let moved = try frame.terminal.followOutput()
    if cleared || moved { try redraw() }
  }

  nonisolated func scroll(_ command: TerminalScrollCommand) {
    submit { window in
      guard let frame = window.frame else { return }
      let moved =
        switch command {
        case .top: try frame.terminal.scrollToTop()
        case .bottom: try frame.terminal.followOutput()
        case .rows(let rows): try frame.terminal.scrollViewport(by: rows)
        }
      if moved { try window.redraw() }
    }
  }

  nonisolated func wheel(_ gesture: WheelGesture) {
    submit { window in
      guard let frame = window.frame, let session = window.session else { return }
      let rows = window.motion.rows(
        deltaY: gesture.delta, precise: gesture.precise,
        cellHeight: Double(frame.grid.cellHeight), began: gesture.began)
      guard rows != 0 else { return }
      let changed =
        if gesture.modifiers.contains(.shift) {
          try frame.terminal.scrollViewport(by: rows)
        } else {
          try session.wheel(
            rows: rows, grid: frame.grid, x: gesture.point.x, y: gesture.point.y,
            control: gesture.modifiers.contains(.control),
            option: gesture.modifiers.contains(.option))
        }
      if changed { try window.redraw() }
    }
  }

  public nonisolated func setVisible(_ visible: Bool) {
    submit { window in
      guard window.visible != visible else { return }
      window.visible = visible
      if visible { try window.redraw() }
    }
  }

  public nonisolated func close() {
    queue.async { self.assumeIsolated { $0.stop() } }
  }

  /// Check and stop in one turn on the PTY queue, before accepting any more input.
  public func closeIfIdle() -> Bool {
    if phase == .stopping { return true }
    guard phase == .running, session?.canCloseWithoutConfirmation == true else { return false }
    stop()
    return true
  }

  private func fit(width: Int, height: Int, scale: Double) throws {
    let surface: TerminalSurface
    if let current = (pendingFrame ?? frame)?.surface, current.scale == scale,
      current.matches(appearance)
    {
      surface = current
    } else {
      surface = try TerminalSurface(
        scale: scale, transparentBackground: transparentBackground, appearance: appearance)
    }
    guard let grid = surface.grid(width: width, height: height) else { return }
    if let frame {
      pendingFrame = WindowFrame(grid: grid, surface: surface, terminal: frame.terminal)
      try redraw()
      return
    }
    let session = try PTYSession(program: program, grid: grid, appearance: appearance)
    self.session = session
    frame = try WindowFrame(grid: grid, surface: surface, terminal: session.attach())
    let source = DispatchSource.makeReadSource(fileDescriptor: session.master, queue: queue)
    reader = source
    activate(source) { try $0.read() }
  }

  /// Resizing Ghostty ends synchronized output, so apply only the latest size after the update.
  private func redraw(force: Bool = false) throws {
    guard let session, let current = frame else { return }
    if try current.terminal.synchronizedOutput {
      guard force else { return scheduleRedraw(.synchronizedOutput) }
      try session.endSynchronizedOutput()
    }
    if let next = pendingFrame {
      pendingFrame = nil
      frame = next
      if !current.grid.hasSameTerminalSize(as: next.grid) {
        try session.resize(next.grid)
        if visible, !force, try next.terminal.state().alternate {
          return scheduleRedraw(.resize)
        }
      } else if renderTimeout?.delay == .resize {
        return
      }
    }
    cancelRedraw()
    if visible, let frame { try display(frame) }
  }

  /// Neither continued resizing nor an unterminated update can extend its own deadline.
  private func scheduleRedraw(_ delay: RedrawDelay) {
    guard renderTimeout?.delay != delay else { return }
    cancelRedraw()
    let timer = DispatchSource.makeTimerSource(queue: queue)
    renderTimeout = (delay, timer)
    timer.schedule(deadline: .now() + .milliseconds(delay.rawValue))
    activate(timer) { try $0.redraw(force: true) }
  }

  private func cancelRedraw() {
    renderTimeout?.timer.cancel()
    renderTimeout = nil
  }

  private func activate(_ source: DispatchSourceProtocol, work: @escaping Work) {
    sources.enter()
    source.setEventHandler { [weak self] in self?.assumeIsolated { $0.perform(work) } }
    source.setCancelHandler { [sources] in sources.leave() }
    source.activate()
  }

  private func armWriter() {
    guard let session, session.hasPendingWrites, writer == nil else { return }
    let source = DispatchSource.makeWriteSource(fileDescriptor: session.master, queue: queue)
    writer = source
    activate(source) { try $0.write() }
  }

  private func write() throws {
    guard let session else { return }
    try session.flush()
    if !session.hasPendingWrites {
      writer?.cancel()
      writer = nil
    }
  }

  /// Drain at most eight 16 KiB chunks per event so input can run between bursts.
  private func read() throws {
    guard let session else { return }
    var changed = false
    var eof = false
    do {
      for _ in 0..<8 {
        guard try session.receiveAvailable() != nil else { break }
        changed = true
      }
    } catch Failure.closed {
      eof = true
    }
    if changed || (eof && renderTimeout != nil) { try redraw(force: eof) }
    if eof { throw Failure.closed }
  }

  private func finishChild() {
    do {
      waitStatus = try session?.waitForExit()
      stop()
    } catch is PTYSession.LaunchError {
      fail(.launchFailed)
    } catch {
      fail()
    }
  }

  private func fail(_ reason: Event = .failed) {
    phase = .failed
    cancelSources()
    event(session == nil ? .launchFailed : reason)
  }

  private func stop() {
    guard phase != .stopping else { return }
    phase = .stopping
    cancelSources()
    sources.notify(queue: queue) { self.assumeIsolated { $0.releaseSession() } }
  }

  /// Dispatch may still use the descriptor until its cancellation handler runs.
  private func cancelSources() {
    cancelRedraw()
    reader?.cancel()
    writer?.cancel()
    reader = nil
    writer = nil
  }

  private func releaseSession() {
    pendingFrame = nil
    frame = nil
    session = nil
    event(.stopped)
  }
}
