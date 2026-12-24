/// All the values to tune by hand are here.
public enum Tuning {
    public static let leftEdge = 0.12
    public static let rightEdge = 0.88
    public static let bottomEdge = 0.15
    public static let topEdge = 0.85
    public static let activationDistance = 0.02
    public static let videoSecondsPerWidth = 120.0
    public static let step = 0.05
    public static let tapDuration = 0.3
}

public struct Point: Equatable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public enum Zone: Equatable {
    case left, right, top, topLeft, topRight, bottom, bottomLeft, bottomRight, center

    public init(_ p: Point) {
        let low = p.y < Tuning.bottomEdge
        let high = p.y > Tuning.topEdge
        if p.x < Tuning.leftEdge {
            self = low ? .bottomLeft : high ? .topLeft : .left
        } else if p.x > Tuning.rightEdge {
            self = low ? .bottomRight : high ? .topRight : .right
        } else {
            self = low ? .bottom : high ? .top : .center
        }
    }
}
