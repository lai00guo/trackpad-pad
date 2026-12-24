import Carbon
import CoreGraphics

/// Undo and redo in the app in the foreground, with ⌘Z and ⌘⇧Z.
enum History {
    /// Negative steps undo, positive steps redo.
    static func move(by steps: Int) {
        guard let key = keyCode(for: "z") else { return }
        for _ in 0..<abs(steps) {
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
                event?.flags = steps < 0 ? .maskCommand : [.maskCommand, .maskShift]
                event?.setIntegerValueField(.eventSourceUserData, value: ownEventMark)
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    /// Letters move between layouts: on a French keyboard, the US Z key is W, and ⌘W closes the window.
    static func keyCode(for letter: String) -> CGKeyCode? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        return data.withUnsafeBytes { bytes in
            let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress!
            return (0..<128).first { code in
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                                            OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, 4, &length, &characters)
                return status == noErr && String(utf16CodeUnits: characters, count: length) == letter
            }
        }
    }
}
