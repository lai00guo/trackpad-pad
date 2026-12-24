import Testing
import PadCore

private func p(_ x: Double, _ y: Double) -> Point { Point(x: x, y: y) }

private extension PadSession {
    /// For tests where time doesn't matter.
    mutating func touch(count: Int, at p: Point) -> PadEvent? { touch(count: count, at: p, time: 0) }
}

private func armed() -> PadSession {
    var s = PadSession()
    s.commandDown()
    return s
}

/// A session with the volume slider already active, finger at (0.95, 0.55).
private func volumeActive() -> PadSession {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.95, 0.50))
    #expect(s.touch(count: 1, at: p(0.95, 0.55)) == .began(.volume))
    return s
}

@Test func withoutCommandNothingHappens() {
    var s = PadSession()
    #expect(s.touch(count: 1, at: p(0.95, 0.5)) == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.8)) == nil)
    #expect(s.activeSlider == nil)
}

@Test func fingerAlreadyDownWhenCommandIsPressedIsIgnoredUntilLifted() {
    var s = PadSession()
    _ = s.touch(count: 1, at: p(0.95, 0.5))
    s.commandDown()
    #expect(s.touch(count: 1, at: p(0.95, 0.8)) == nil)
    _ = s.touch(count: 0, at: p(0, 0))
    #expect(s.touch(count: 1, at: p(0.95, 0.5)) == .landed(.right))
}

@Test func smallMovementDoesNotActivate() {
    var s = armed()
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == .landed(.right))
    #expect(s.touch(count: 1, at: p(0.95, 0.51)) == nil)
    #expect(s.activeSlider == nil)
}

@Test func activationDoesNotJump() {
    var s = volumeActive()
    guard case .moved(.volume, let d)? = s.touch(count: 1, at: p(0.95, 0.60)) else {
        Issue.record("expected moved"); return
    }
    #expect(abs(d - 0.05) < 1e-9)
}

@Test func leftEdgeIsBrightnessAndDownIsNegative() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.05, 0.50))
    #expect(s.touch(count: 1, at: p(0.05, 0.45)) == .began(.brightness))
    guard case .moved(.brightness, let d)? = s.touch(count: 1, at: p(0.05, 0.40)) else {
        Issue.record("expected moved"); return
    }
    #expect(abs(d + 0.05) < 1e-9)
}

@Test func sidewaysMovementOnSideEdgeDoesNotActivate() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.95, 0.50))
    #expect(s.touch(count: 1, at: p(0.90, 0.50)) == nil)
}

// Rule 1
@Test func rule1_zoneStaysTheSameUntilLift() {
    var s = volumeActive()
    guard case .moved(.volume, _)? = s.touch(count: 1, at: p(0.50, 0.70)) else {
        Issue.record("expected volume to continue"); return
    }
    #expect(s.touch(count: 0, at: p(0, 0)) == .ended(.volume))
    #expect(s.activeSlider == nil)
    #expect(s.touch(count: 1, at: p(0.05, 0.50)) == .landed(.left))
}

// Rule 2
@Test(arguments: [
    (0.05, 0.10, 0.12, 0.11, Slider.video), (0.05, 0.05, 0.06, 0.12, .brightness),
    (0.95, 0.10, 0.88, 0.11, .video), (0.95, 0.05, 0.94, 0.12, .volume),
    (0.05, 0.90, 0.12, 0.89, .history), (0.05, 0.95, 0.06, 0.88, .brightness),
    (0.95, 0.90, 0.88, 0.89, .history), (0.95, 0.95, 0.94, 0.88, .volume),
])
func rule2_firstDirectionDecidesInCorners(x0: Double, y0: Double, x1: Double, y1: Double, expected: Slider) {
    var s = armed()
    _ = s.touch(count: 1, at: p(x0, y0))
    #expect(s.touch(count: 1, at: p(x1, y1)) == .began(expected))
}

// Rule 3
@Test func rule3_startingFromCenterDoesNothingUntilLift() {
    var s = armed()
    #expect(s.touch(count: 1, at: p(0.50, 0.50)) == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.80)) == nil)
    _ = s.touch(count: 0, at: p(0, 0))
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == .landed(.right))
}

// Rule 4
@Test func rule4_secondFingerCancelsUntilAllLifted() {
    var s = volumeActive()
    #expect(s.touch(count: 2, at: p(0.95, 0.60)) == .ended(.volume))
    #expect(s.touch(count: 1, at: p(0.95, 0.70)) == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.90)) == nil)
    _ = s.touch(count: 0, at: p(0, 0))
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == .landed(.right))
}

@Test func rule4_twoFingersFromTheStartDoNothing() {
    var s = armed()
    #expect(s.touch(count: 2, at: p(0.95, 0.50)) == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.80)) == nil)
}

// Rule 5
@Test func rule5_otherKeyDisablesUntilCommandIsReleased() {
    var s = volumeActive()
    #expect(s.otherKeyDown() == .ended(.volume))
    _ = s.touch(count: 0, at: p(0, 0))
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == nil)
    _ = s.touch(count: 0, at: p(0, 0))
    #expect(s.commandUp() == nil)
    s.commandDown()
    #expect(s.touch(count: 1, at: p(0.95, 0.50)) == .landed(.right))
}

// Rule 6
@Test func rule6_releasingCommandStopsImmediately() {
    var s = volumeActive()
    #expect(s.commandUp() == .ended(.volume))
    #expect(s.activeSlider == nil)
    #expect(s.touch(count: 1, at: p(0.95, 0.90)) == nil)
}

@Test func topEdgeMovesThroughHistoryAndLeftIsNegative() {
    var s = armed()
    #expect(s.touch(count: 1, at: p(0.50, 0.95)) == .landed(.top))
    #expect(s.touch(count: 1, at: p(0.45, 0.95)) == .began(.history))
    guard case .moved(.history, let d)? = s.touch(count: 1, at: p(0.35, 0.90)) else {
        Issue.record("expected moved"); return
    }
    #expect(abs(d + 0.10) < 1e-9)
    #expect(s.touch(count: 0, at: p(0, 0)) == .ended(.history))
}

@Test func verticalMovementOnTopEdgeDoesNotActivate() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.50, 0.95))
    #expect(s.touch(count: 1, at: p(0.50, 0.60)) == nil)
}
