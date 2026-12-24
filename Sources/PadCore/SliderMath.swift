public enum SliderMath {
    /// Volume or brightness: the full height is 100%.
    public static func level(_ value: Double, movedBy delta: Double) -> Double {
        min(max(value + delta, 0), 1)
    }

    public static func videoPosition(_ seconds: Double, movedBy delta: Double, duration: Double) -> Double {
        min(max(seconds + delta * Tuning.videoSecondsPerWidth, 0), duration)
    }

    /// `elapsed` is the position at `timestamp`: adds the time played since then.
    public static func livePosition(elapsed: Double, rate: Double, timestamp: Double?, now: Double) -> Double {
        guard let timestamp else { return elapsed }
        return elapsed + rate * (now - timestamp)
    }

    public static func timeText(_ seconds: Double) -> String {
        let total = Int(seconds)
        let h = total / 3600, m = total / 60 % 60, s = total % 60
        func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return h > 0 ? "\(h):\(two(m)):\(two(s))" : "\(m):\(two(s))"
    }
}

/// Turns continuous movement into whole steps of `Tuning.step`.
public struct StepCounter {
    private var rest = 0.0

    public init() {}

    public mutating func add(_ delta: Double) -> Int {
        rest += delta
        // The margin avoids losing a step to Double rounding.
        let steps = Int(rest / Tuning.step + (rest < 0 ? -1e-6 : 1e-6))
        rest -= Double(steps) * Tuning.step
        return steps
    }
}
