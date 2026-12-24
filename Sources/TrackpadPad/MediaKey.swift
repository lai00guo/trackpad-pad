import AppKit

/// The keyboard's play/pause key: works even if the video is in the background.
enum MediaKey {
    private static let playPause = 16 // NX_KEYTYPE_PLAY

    static func pressPlayPause() {
        for (state, flags) in [(0xA, 0xA00), (0xB, 0xB00)] { // down, up
            NSEvent.otherEvent(with: .systemDefined, location: .zero,
                               modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(flags)),
                               timestamp: 0, windowNumber: 0, context: nil,
                               subtype: 8, // NX_SUBTYPE_AUX_CONTROL_BUTTONS
                               data1: playPause << 16 | state << 8, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    }
}
