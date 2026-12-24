import AppKit
import PadCore

/// The keyboard's media keys: they work even if the player is in the background.
enum MediaKey {
    static func press(_ button: MediaButton) {
        let key = switch button {
        case .playPause: 16 // NX_KEYTYPE_PLAY
        case .next: 17 // NX_KEYTYPE_NEXT
        case .previous: 18 // NX_KEYTYPE_PREVIOUS
        }
        for (state, flags) in [(0xA, 0xA00), (0xB, 0xB00)] { // down, up
            NSEvent.otherEvent(with: .systemDefined, location: .zero,
                               modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(flags)),
                               timestamp: 0, windowNumber: 0, context: nil,
                               subtype: 8, // NX_SUBTYPE_AUX_CONTROL_BUTTONS
                               data1: key << 16 | state << 8, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
