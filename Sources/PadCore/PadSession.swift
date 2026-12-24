public enum Slider: Equatable { case volume, brightness, video, history }

/// Buttons on the bottom edge, pressed with a short tap.
public enum MediaButton: Equatable { case previous, playPause, next }

public enum PadEvent: Equatable {
    /// A finger landed on an edge; the slider hasn't started yet.
    case landed(Zone)
    case began(Slider)
    /// Movement since the last event, as a fraction of the trackpad.
    case moved(Slider, Double)
    case ended(Slider)
    case tapped(MediaButton)
}

public struct PadSession {
    private enum Finger {
        case up
        /// Down, but ignored until all fingers have lifted.
        case ignored
        /// `canTap` becomes false once the finger has moved too much for a tap.
        case waiting(Zone, start: Point, since: Double, canTap: Bool)
        case sliding(Slider, last: Point)
    }

    private var armed = false
    private var finger = Finger.up

    public init() {}

    public var activeSlider: Slider? {
        if case .sliding(let slider, _) = finger { return slider }
        return nil
    }

    /// True from when a finger lands on an edge until ⌘ is released or the trackpad is used normally.
    /// It outlasts the finger because "tap to click" sends its click after the lift.
    public private(set) var blocksClicks = false

    public mutating func commandDown() { armed = true }

    public mutating func commandUp() -> PadEvent? { disarm() }

    /// Another key with ⌘ held is a shortcut: stay inactive until ⌘ is released.
    public mutating func otherKeyDown() -> PadEvent? { disarm() }

    public mutating func touch(count: Int, at p: Point, time: Double) -> PadEvent? {
        if count == 0 {
            if case .waiting(let zone, let start, let since, true) = finger, time - since <= Tuning.tapDuration,
               let button = Self.button(for: zone, x: start.x) {
                finger = .up
                return .tapped(button)
            }
            return stop(leaving: .up)
        }
        if count > 1 {
            blocksClicks = false
            return stop(leaving: .ignored)
        }

        switch finger {
        case .up:
            let zone = Zone(p)
            guard armed, zone != .center else {
                finger = .ignored
                blocksClicks = false
                return nil
            }
            finger = .waiting(zone, start: p, since: time, canTap: true)
            blocksClicks = true
            return .landed(zone)

        case .ignored:
            return nil

        case .waiting(let zone, let start, let since, let canTap):
            let dx = p.x - start.x, dy = p.y - start.y
            guard let slider = Self.slider(for: zone, dx: dx, dy: dy) else {
                let still = max(abs(dx), abs(dy)) < Tuning.activationDistance
                finger = .waiting(zone, start: start, since: since, canTap: canTap && still)
                return nil
            }
            finger = .sliding(slider, last: p)
            return .began(slider)

        case .sliding(let slider, let last):
            finger = .sliding(slider, last: p)
            switch slider {
            case .video, .history: return .moved(slider, p.x - last.x)
            case .volume, .brightness: return .moved(slider, p.y - last.y)
            }
        }
    }

    private mutating func disarm() -> PadEvent? {
        armed = false
        blocksClicks = false
        if case .up = finger { return nil }
        return stop(leaving: .ignored)
    }

    private mutating func stop(leaving next: Finger) -> PadEvent? {
        let slider = activeSlider
        finger = next
        return slider.map { .ended($0) }
    }

    private static func button(for zone: Zone, x: Double) -> MediaButton? {
        switch zone {
        case .bottom, .bottomLeft, .bottomRight:
            return x < 1.0 / 3 ? .previous : x > 2.0 / 3 ? .next : .playPause
        case .left, .right, .top, .topLeft, .topRight, .center: return nil
        }
    }

    /// The slider to activate, or nil if the finger hasn't moved enough yet.
    private static func slider(for zone: Zone, dx: Double, dy: Double) -> Slider? {
        let horizontal = abs(dx) >= Tuning.activationDistance
        let vertical = abs(dy) >= Tuning.activationDistance
        switch zone {
        case .left: return vertical ? .brightness : nil
        case .right: return vertical ? .volume : nil
        case .bottom: return horizontal ? .video : nil
        case .top: return horizontal ? .history : nil
        case .bottomLeft, .bottomRight, .topLeft, .topRight:
            guard horizontal || vertical else { return nil }
            if abs(dx) > abs(dy) { return zone == .bottomLeft || zone == .bottomRight ? .video : .history }
            return zone == .bottomLeft || zone == .topLeft ? .brightness : .volume
        case .center: return nil
        }
    }
}
