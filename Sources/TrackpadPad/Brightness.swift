import CoreGraphics

/// Brightness of the built-in display, with the private DisplayServices framework.
final class Brightness {
    private typealias Get = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (UInt32, Float) -> Int32

    private let framework = PrivateFramework("DisplayServices")

    /// nil if the built-in display is off or its brightness can't be adjusted.
    func read() -> Double? {
        guard let display = builtInDisplay(),
              let get = framework.symbol("DisplayServicesGetBrightness", as: Get.self) else { return nil }
        var value: Float = 0
        return get(display, &value) == 0 ? Double(value) : nil
    }

    func write(_ value: Double) {
        guard let display = builtInDisplay() else { return }
        _ = framework.symbol("DisplayServicesSetBrightness", as: Set.self)?(display, Float(value))
    }

    private func builtInDisplay() -> CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(16, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }
}
