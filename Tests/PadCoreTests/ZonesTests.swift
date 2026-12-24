import Testing
import PadCore

@Test(arguments: [
    (0.05, 0.50, Zone.left), (0.95, 0.50, .right), (0.50, 0.05, .bottom),
    (0.05, 0.05, .bottomLeft), (0.95, 0.05, .bottomRight), (0.50, 0.50, .center),
    (0.50, 0.95, .top), (0.05, 0.95, .topLeft), (0.95, 0.95, .topRight),
])
func zoneFromCoordinates(x: Double, y: Double, expected: Zone) {
    #expect(Zone(Point(x: x, y: y)) == expected)
}
