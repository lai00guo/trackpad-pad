import AppKit
import PadCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var session = PadSession()
    private let hud = HUD()
    private let volume = Volume()
    private let brightness = Brightness()
    private let keys = KeyAndPointer()
    private lazy var video = VideoSeek { [hud] in hud.show(symbol: "play.rectangle.fill", text: $0) }
    private lazy var touches = TouchReader { [weak self] count, point in
        guard let self else { return }
        self.handle(self.session.touch(count: count, at: point))
    }

    /// Valore corrente di volume o luminosità durante il gesto; nil se non regolabile.
    private var level: Double?
    private var haptics = StepCounter()

    private var statusItem: NSStatusItem!
    private let toggleItem = NSMenuItem(title: "Attivo", action: #selector(toggle), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "Trackpad Pad")
        let menu = NSMenu()
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(NSMenuItem(title: "Esci", action: #selector(NSApplication.terminate), keyEquivalent: ""))
        statusItem.menu = menu

        keys.onCommandDown = { [weak self] in self?.session.commandDown() }
        keys.onCommandUp = { [weak self] in self.map { $0.handle($0.session.commandUp()) } }
        keys.onOtherKey = { [weak self] in self.map { $0.handle($0.session.otherKeyDown()) } }
        keys.isSliding = { [weak self] in self?.session.activeSlider != nil }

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
            hud.show(symbol: "lock.fill", text: "Manca il permesso")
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
            }
            showLevel(slider)
        case .moved(.video, let delta):
            video.move(by: delta)
            tick(delta)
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
        case .landed, .ended, nil:
            break
        }
    }

    private func tick(_ delta: Double) {
        guard haptics.add(delta) != 0 else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    private func showLevel(_ slider: Slider) {
        hud.show(symbol: slider == .volume ? "speaker.wave.2.fill" : "sun.max.fill",
                 text: level.map { "\(Int(($0 * 100).rounded()))%" } ?? "Non regolabile")
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
