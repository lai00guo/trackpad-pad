import AppKit
import PadCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var session = PadSession()
    private let hud = HUD()
    private let volume = Volume()
    private let brightness = Brightness()
    private let keys = KeyAndPointer()
    private lazy var video = VideoSeek { [hud] in hud.show(symbol: "play.rectangle.fill", text: $0) }
    private lazy var touches = TouchReader { [weak self] count, point, time in
        guard let self else { return }
        self.handle(self.session.touch(count: count, at: point, time: time))
    }

    /// Current volume or brightness during the gesture; nil if not adjustable.
    private var level: Double?
    private var haptics = StepCounter()
    /// Undo (negative) or redo steps sent during the gesture.
    private var historySteps = 0

    private var statusItem: NSStatusItem!
    private let toggleItem = NSMenuItem(title: "Enabled", action: #selector(toggle), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "Trackpad Pad")
        let menu = NSMenu()
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate), keyEquivalent: ""))
        statusItem.menu = menu

        keys.onCommandDown = { [weak self] in self?.session.commandDown() }
        keys.onCommandUp = { [weak self] in self.map { $0.handle($0.session.commandUp()) } }
        keys.onOtherKey = { [weak self] in self.map { $0.handle($0.session.otherKeyDown()) } }
        keys.isSliding = { [weak self] in self?.session.activeSlider != nil }
        keys.blocksClicks = { [weak self] in self?.session.blocksClicks ?? false }

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        toggle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        keys.stop()
        touches.stop()
    }

    @objc private func toggle() {
        if toggleItem.state == .on {
            keys.stop()
            touches.stop()
            toggleItem.state = .off
        } else if keys.start() {
            touches.start()
            toggleItem.state = .on
        } else {
            hud.show(symbol: "lock.fill", text: "Permission missing")
        }
    }

    @objc private func didWake() {
        guard toggleItem.state == .on else { return }
        handle(session.commandUp())
        touches.stop()
        touches.start()
    }

    private func handle(_ event: PadEvent?) {
        switch event {
        case .landed(.bottom), .landed(.bottomLeft), .landed(.bottomRight):
            video.prepare()
        case .began(let slider):
            haptics = StepCounter()
            switch slider {
            case .volume: level = volume.read()
            case .brightness: level = brightness.read()
            case .video: return
            case .history:
                historySteps = 0
                showHistory()
                return
            }
            showLevel(slider)
        case .moved(.video, let delta):
            video.move(by: delta)
            tick(delta)
        case .moved(.history, let delta):
            let steps = haptics.add(delta)
            guard steps != 0 else { return }
            History.move(by: steps)
            historySteps += steps
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            showHistory()
        case .moved(let slider, let delta):
            guard let old = level else { return }
            let new = SliderMath.level(old, movedBy: delta)
            level = new
            if slider == .volume {
                volume.write(new)
                if new > old { volume.unmute() }
            } else {
                brightness.write(new)
            }
            tick(new - old)
            showLevel(slider)
        case .ended(.video):
            video.end()
        case .tapped(let button):
            MediaKey.press(button)
            switch button {
            case .previous: hud.show(symbol: "backward.end.fill", text: "Previous")
            case .playPause: hud.show(symbol: "playpause.fill", text: "Play / Pause")
            case .next: hud.show(symbol: "forward.end.fill", text: "Next")
            }
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        case .landed, .ended, nil:
            break
        }
    }

    private func tick(_ delta: Double) {
        guard haptics.add(delta) != 0 else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    private func showHistory() {
        hud.show(symbol: historySteps > 0 ? "arrow.uturn.forward" : "arrow.uturn.backward",
                 text: historySteps == 0 ? "Undo / Redo" : "\(historySteps < 0 ? "Undo" : "Redo") × \(abs(historySteps))")
    }

    private func showLevel(_ slider: Slider) {
        hud.show(symbol: slider == .volume ? "speaker.wave.2.fill" : "sun.max.fill",
                 text: level.map { "\(Int(($0 * 100).rounded()))%" } ?? "Not adjustable")
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
