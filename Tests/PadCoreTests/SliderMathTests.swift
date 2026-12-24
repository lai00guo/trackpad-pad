import Testing
import PadCore

// Regola 7
@Test func rule7_levelStaysBetweenZeroAndOne() {
    #expect(abs(SliderMath.level(0.5, movedBy: 0.25) - 0.75) < 1e-9)
    #expect(SliderMath.level(0.9, movedBy: 0.5) == 1)
    #expect(SliderMath.level(0.1, movedBy: -0.5) == 0)
}

@Test func rule7_videoStaysInsideDuration() {
    #expect(abs(SliderMath.videoPosition(100, movedBy: 0.5, duration: 600) - 160) < 1e-9)
    #expect(SliderMath.videoPosition(590, movedBy: 0.5, duration: 600) == 600)
    #expect(SliderMath.videoPosition(10, movedBy: -0.5, duration: 600) == 0)
}

@Test func livePositionAddsTimePlayedSinceTimestamp() {
    #expect(SliderMath.livePosition(elapsed: 100, rate: 1, timestamp: 1000, now: 1030) == 130)
    #expect(SliderMath.livePosition(elapsed: 100, rate: 0, timestamp: 1000, now: 1030) == 100)
    #expect(SliderMath.livePosition(elapsed: 100, rate: 1, timestamp: nil, now: 1030) == 100)
}

@Test func timeTextUsesHoursOnlyWhenNeeded() {
    #expect(SliderMath.timeText(760) == "12:40")
    #expect(SliderMath.timeText(5) == "0:05")
    #expect(SliderMath.timeText(3725) == "1:02:05")
}

@Test func stepCounterKeepsTheRemainder() {
    var c = StepCounter()
    #expect(c.add(0.03) == 0)
    #expect(c.add(0.03) == 1)
    #expect(c.add(0.09) == 2)
    #expect(c.add(-0.16) == -3)
}
