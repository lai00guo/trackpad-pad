import AppKit
import PadCore

private typealias FrameCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

/// The C callback can't capture context, so it goes through here. Main thread only.
private var onTouch: ((Int, Point, Double) -> Void)?

private let frameCallback: FrameCallback = { _, data, count, time, _ in
    var point = Point(x: 0, y: 0)
    if count > 0, let data {
        // First finger only: the size of each element isn't verified.
        point.x = Double(data.load(fromByteOffset: 32, as: Float.self))
        point.y = Double(data.load(fromByteOffset: 36, as: Float.self))
    }
    DispatchQueue.main.async { onTouch?(Int(count), point, time) }
    return 0
}

/// Reads fingers from the trackpad with the private MultitouchSupport framework.
final class TouchReader {
    private typealias Create = @convention(c) () -> UnsafeMutableRawPointer?
    private typealias Register = @convention(c) (UnsafeMutableRawPointer, FrameCallback) -> Void
    private typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    private typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Int32

    private let framework = PrivateFramework("MultitouchSupport")
    private var device: UnsafeMutableRawPointer?

    init(handler: @escaping (Int, Point, Double) -> Void) {
        onTouch = handler
    }

    func start() {
        guard device == nil,
              let create = framework.symbol("MTDeviceCreateDefault", as: Create.self),
              let register = framework.symbol("MTRegisterContactFrameCallback", as: Register.self),
              let start = framework.symbol("MTDeviceStart", as: Start.self),
              let created = create() else { return }
        register(created, frameCallback)
        if start(created, 0) == 0 { device = created }
    }

    func stop() {
        guard let device else { return }
        _ = framework.symbol("MTDeviceStop", as: Stop.self)?(device)
        self.device = nil
    }
}
