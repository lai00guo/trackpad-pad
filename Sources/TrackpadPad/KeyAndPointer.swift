import CoreGraphics
import Foundation

/// Listens for the right ⌘ and other keys; holds the pointer and blocks clicks when asked.
final class KeyAndPointer {
    var onCommandDown: () -> Void = {}
    var onCommandUp: () -> Void = {}
    var onOtherKey: () -> Void = {}
    var isSliding: () -> Bool = { false }
    var blocksClicks: () -> Bool = { false }

    private static let rightCommandKey: Int64 = 54
    /// NX_DEVICERCMDKEYMASK: tells the right ⌘ apart even if the left one is held.
    private static let rightCommandFlag: UInt64 = 0x10

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    /// Buttons whose "down" was dropped: their "up" must be dropped too.
    private var droppedButtons = Set<Int64>()

    /// false if the permission to control the Mac is missing.
    func start() -> Bool {
        let types: [CGEventType] = [
            .flagsChanged, .keyDown, .mouseMoved,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged,
        ]
        let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                let me = Unmanaged<KeyAndPointer>.fromOpaque(context!).takeUnretainedValue()
                return me.passes(type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.tap = tap
        self.source = source
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
        droppedButtons = []
        onCommandUp()
    }

    /// false to drop the event.
    private func passes(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // The release of ⌘ may have been missed in the meantime.
            onCommandUp()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return true

        case .flagsChanged:
            if event.getIntegerValueField(.keyboardEventKeycode) == Self.rightCommandKey {
                event.flags.rawValue & Self.rightCommandFlag != 0 ? onCommandDown() : onCommandUp()
            }
            return true

        case .keyDown:
            if event.getIntegerValueField(.eventSourceUserData) != ownEventMark { onOtherKey() }
            return true

        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard blocksClicks() else { return true }
            droppedButtons.insert(event.getIntegerValueField(.mouseEventButtonNumber))
            return false

        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            return droppedButtons.remove(event.getIntegerValueField(.mouseEventButtonNumber)) == nil

        default:
            return !isSliding()
        }
    }
}
