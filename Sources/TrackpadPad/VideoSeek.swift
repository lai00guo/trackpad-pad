import CoreGraphics
import Foundation
import PadCore

/// Written into the events the app generates, so the tap can recognize them.
let ownEventMark: Int64 = 0x5061_6421

/// Moves the video: real position if possible, otherwise the ← → keys.
final class VideoSeek {
    private enum Mode {
        case loading(pending: Double)
        case position(target: Double, duration: Double)
        case arrows
    }

    private let show: (String) -> Void
    private var mode = Mode.arrows
    private var gesture = 0
    private var arrowSteps = StepCounter()
    private var lastSend = Date.distantPast
    private var sending = false
    private var moved = false
    private var finished = false
    private var lastEnd = Date.distantPast
    /// Becomes false if a seek had no effect: from then on the arrow keys are used.
    private var positionWorks = true

    init(show: @escaping (String) -> Void) { self.show = show }

    /// Finger down: reads the position right away, so it's ready when the slider starts.
    func prepare() {
        // Quick taps in a row add up instead of starting over from a position that may be out of date.
        if moved, Date().timeIntervalSince(lastEnd) < 2 {
            switch mode {
            case .loading: return
            case .position:
                gesture += 1
                moved = false
                finished = false
                return
            case .arrows: break
            }
        }
        gesture += 1
        arrowSteps = StepCounter()
        moved = false
        finished = false
        guard positionWorks else { mode = .arrows; return }
        mode = .loading(pending: 0)
        let current = gesture
        NowPlaying.read { [weak self] state in
            guard let self, self.gesture == current else { return }
            self.loaded(state)
        }
    }

    func move(by delta: Double) {
        moved = true
        switch mode {
        case .loading(let pending):
            mode = .loading(pending: pending + delta)
        case .position(let target, let duration):
            let next = SliderMath.videoPosition(target, movedBy: delta, duration: duration)
            mode = .position(target: next, duration: duration)
            showPosition()
            if !sending, Date().timeIntervalSince(lastSend) >= 0.2 { send(next) }
        case .arrows:
            sendArrows(delta)
        }
    }

    func skip(forward: Bool) {
        move(by: (forward ? 1 : -1) * Tuning.skipSeconds / Tuning.videoSecondsPerWidth)
        end()
    }

    func end() {
        finished = true
        lastEnd = Date()
        if case .position(let target, _) = mode, moved { sendFinal(target) }
    }

    private func loaded(_ state: NowPlaying.State?) {
        guard case .loading(let pending) = mode else { return }
        guard let state else {
            mode = .arrows
            sendArrows(pending)
            return
        }
        let target = SliderMath.videoPosition(state.position, movedBy: pending, duration: state.duration)
        mode = .position(target: target, duration: state.duration)
        guard moved else { return }
        showPosition()
        if finished { sendFinal(target) }
    }

    private func showPosition() {
        guard case .position(let target, let duration) = mode else { return }
        show("\(SliderMath.timeText(target)) / \(SliderMath.timeText(duration))")
    }

    private func send(_ seconds: Double) {
        sending = true
        lastSend = Date()
        NowPlaying.seek(to: seconds) { [weak self] in self?.sending = false }
    }

    /// Last seek of the gesture, then checks that the video really moved.
    private func sendFinal(_ target: Double) {
        let current = gesture
        NowPlaying.seek(to: target) { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                guard let self, self.gesture == current else { return }
                NowPlaying.read { state in
                    guard self.gesture == current, let state else { return }
                    if abs(state.position - target) > 5 { self.positionWorks = false }
                }
            }
        }
    }

    private func sendArrows(_ delta: Double) {
        let steps = arrowSteps.add(delta)
        guard steps != 0 else { return }
        show(steps > 0 ? "▶▶" : "◀◀")
        for _ in 0..<abs(steps) {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: steps > 0 ? 124 : 123, keyDown: down)
                // ⌘ is held: without clearing the modifiers, ⌘← would change page in the browser.
                event?.flags = []
                event?.setIntegerValueField(.eventSourceUserData, value: ownEventMark)
                event?.post(tap: .cghidEventTap)
            }
        }
    }
}
