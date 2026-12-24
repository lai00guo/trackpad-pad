public enum Slider: Equatable { case volume, brightness, video }

public enum PadEvent: Equatable {
    /// A finger landed on an edge; the slider hasn't started yet.
    case landed(Zone)
    case began(Slider)
    /// Movement since the last event, as a fraction of the trackpad.
    case moved(Slider, Double)
    case ended(Slider)
}

public struct PadSession {
    private enum Finger {
        case up
        /// Down, but ignored until all fingers have lifted.
        case ignored
        case waiting(Zone, start: Point)
        case sliding(Slider, last: Point)
    }

    private var armed = false
    private var finger = Finger.up

    public init() {}

    public var activeSlider: Slider? {
        if case .sliding(let slider, _) = finger { return slider }
        return nil
    }

    public mutating func commandDown() { armed = true }

    public mutating func commandUp() -> PadEvent? { disarm() }

    /// Another key with ⌘ held is a shortcut: stay inactive until ⌘ is released.
    public mutating func otherKeyDown() -> PadEvent? { disarm() }

    public mutating func touch(count: Int, at p: Point) -> PadEvent? {
        if count == 0 { return stop(leaving: .up) }
        if count > 1 { return stop(leaving: .ignored) }

        switch finger {
        case .up:
            let zone = Zone(p)
            guard armed, zone != .center else {
                finger = .ignored
                return nil
            }
            finger = .waiting(zone, start: p)
            return .landed(zone)

        case .ignored:
            return nil

        case .waiting(let zone, let start):
            guard let slider = Self.slider(for: zone, dx: p.x - start.x, dy: p.y - start.y) else { return nil }
            finger = .sliding(slider, last: p)
            return .began(slider)

        case .sliding(let slider, let last):
            finger = .sliding(slider, last: p)
            return .moved(slider, slider == .video ? p.x - last.x : p.y - last.y)
        }
    }

    private mutating func disarm() -> PadEvent? {
        armed = false
        if case .up = finger { return nil }
        return stop(leaving: .ignored)
    }

    private mutating func stop(leaving next: Finger) -> PadEvent? {
        let slider = activeSlider
        finger = next
        return slider.map { .ended($0) }
    }

    /// The slider to activate, or nil if the finger hasn't moved enough yet.
    private static func slider(for zone: Zone, dx: Double, dy: Double) -> Slider? {
        let horizontal = abs(dx) >= Tuning.activationDistance
        let vertical = abs(dy) >= Tuning.activationDistance
        switch zone {
        case .left: return vertical ? .brightness : nil
        case .right: return vertical ? .volume : nil
        case .bottom: return horizontal ? .video : nil
        case .bottomLeft, .bottomRight:
            guard horizontal || vertical else { return nil }
            if abs(dx) > abs(dy) { return .video }
            return zone == .bottomLeft ? .brightness : .volume
        case .center: return nil
        }
    }
}
