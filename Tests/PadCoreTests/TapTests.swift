import Testing
import PadCore

private func p(_ x: Double, _ y: Double) -> Point { Point(x: x, y: y) }

private func armed() -> PadSession {
    var s = PadSession()
    s.commandDown()
    return s
}

/// Lands at time 10 and lifts after `duration`.
private func tap(_ s: inout PadSession, at point: Point, duration: Double = 0.1) -> PadEvent? {
    _ = s.touch(count: 1, at: point, time: 10)
    return s.touch(count: 0, at: p(0, 0), time: 10 + duration)
}

@Test(arguments: [
    (0.05, MediaButton.previous), (0.20, .previous), (0.50, .playPause), (0.80, .next), (0.95, .next),
])
func tapOnBottomEdgePressesTheButtonUnderTheFinger(x: Double, expected: MediaButton) {
    var s = armed()
    #expect(tap(&s, at: p(x, 0.05)) == .tapped(expected))
}

@Test func tapWorksSeveralTimesInARow() {
    var s = armed()
    #expect(tap(&s, at: p(0.8, 0.05)) == .tapped(.next))
    #expect(tap(&s, at: p(0.8, 0.05)) == .tapped(.next))
}

@Test func tapElsewhereDoesNothing() {
    var s = armed()
    #expect(tap(&s, at: p(0.05, 0.5)) == nil)
    #expect(tap(&s, at: p(0.95, 0.5)) == nil)
    #expect(tap(&s, at: p(0.5, 0.5)) == nil)
    #expect(tap(&s, at: p(0.5, 0.95)) == nil)
}

@Test func restingFingerIsNotATap() {
    var s = armed()
    #expect(tap(&s, at: p(0.5, 0.05), duration: 0.5) == nil)
}

@Test func slidingIsNotATap() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.50, 0.05), time: 10)
    #expect(s.touch(count: 1, at: p(0.55, 0.05), time: 10.05) == .began(.video))
    #expect(s.touch(count: 0, at: p(0, 0), time: 10.1) == .ended(.video))
}

@Test func swipingUpFromTheBottomIsNotATap() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.50, 0.05), time: 10)
    _ = s.touch(count: 1, at: p(0.50, 0.30), time: 10.05)
    _ = s.touch(count: 1, at: p(0.50, 0.05), time: 10.08)
    #expect(s.touch(count: 0, at: p(0, 0), time: 10.1) == nil)
}

@Test func tapIsCanceledBySecondFingerCommandReleaseOrShortcut() {
    var s = armed()
    _ = s.touch(count: 1, at: p(0.5, 0.05), time: 10)
    _ = s.touch(count: 2, at: p(0.5, 0.05), time: 10.05)
    #expect(s.touch(count: 0, at: p(0, 0), time: 10.1) == nil)

    _ = s.touch(count: 1, at: p(0.5, 0.05), time: 11)
    _ = s.commandUp()
    #expect(s.touch(count: 0, at: p(0, 0), time: 11.1) == nil)

    s.commandDown()
    _ = s.touch(count: 1, at: p(0.5, 0.05), time: 12)
    _ = s.otherKeyDown()
    #expect(s.touch(count: 0, at: p(0, 0), time: 12.1) == nil)
}

// With "tap to click" on, macOS sends the click after the finger has lifted.
@Test func clickAfterAnEdgeTapIsBlockedUntilCommandIsReleased() {
    var s = armed()
    #expect(!s.blocksClicks)
    _ = tap(&s, at: p(0.5, 0.05))
    #expect(s.blocksClicks)
    _ = s.commandUp()
    #expect(!s.blocksClicks)
}

@Test func clicksInTheCenterOrWithTwoFingersAreNotBlocked() {
    var s = armed()
    _ = tap(&s, at: p(0.5, 0.05))
    _ = s.touch(count: 1, at: p(0.5, 0.5), time: 11)
    #expect(!s.blocksClicks)
    _ = s.touch(count: 0, at: p(0, 0), time: 11.1)
    _ = s.touch(count: 1, at: p(0.5, 0.05), time: 12)
    _ = s.touch(count: 2, at: p(0.5, 0.05), time: 12.05)
    #expect(!s.blocksClicks)
}
