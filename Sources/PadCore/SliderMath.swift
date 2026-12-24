public enum SliderMath {
    /// Volume o luminosità: tutta l'altezza vale 100%.
    public static func level(_ value: Double, movedBy delta: Double) -> Double {
        min(max(value + delta, 0), 1)
    }

    public static func videoPosition(_ seconds: Double, movedBy delta: Double, duration: Double) -> Double {
        min(max(seconds + delta * Tuning.videoSecondsPerWidth, 0), duration)
    }

    /// `elapsed` è la posizione al momento `timestamp`: aggiunge il tempo riprodotto da allora.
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

/// Trasforma uno spostamento continuo in passi interi da `Tuning.step`.
public struct StepCounter {
    private var rest = 0.0

    public init() {}

    public mutating func add(_ delta: Double) -> Int {
        rest += delta
        // Il margine evita di perdere un passo per l'arrotondamento dei Double.
        let steps = Int(rest / Tuning.step + (rest < 0 ? -1e-6 : 1e-6))
        rest -= Double(steps) * Tuning.step
        return steps
    }
}
