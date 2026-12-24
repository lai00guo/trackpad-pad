import CoreGraphics
import Foundation
import PadCore

/// Valore scritto negli eventi generati dall'app, per riconoscerli nel tap.
let ownEventMark: Int64 = 0x5061_6421

/// Sposta il video: posizione reale se possibile, altrimenti frecce ← →.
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
    /// Diventa false se uno spostamento non ha avuto effetto: da lì in poi si usano le frecce.
    private var positionWorks = true

    init(show: @escaping (String) -> Void) { self.show = show }

    /// Dito appoggiato: legge subito la posizione, così è pronta quando parte il cursore.
    func prepare() {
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

    func end() {
        finished = true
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

    /// Ultimo invio del gesto, poi controlla che il video si sia davvero spostato.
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
                // ⌘ è premuto: senza azzerare i modificatori ⌘← cambierebbe pagina nel browser.
                event?.flags = []
                event?.setIntegerValueField(.eventSourceUserData, value: ownEventMark)
                event?.post(tap: .cghidEventTap)
            }
        }
    }
}
