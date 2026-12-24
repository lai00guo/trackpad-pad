# Trackpad Pad: instructions for building the app

A macOS app for personal use. While you hold the **right ⌘** key, the edges of the trackpad become sliders. When you release it, the trackpad goes back to normal.

## 0. Before starting: what a cloud server can do

A Linux server **cannot build or try this app**: that takes macOS, its frameworks and a real trackpad. So the work is split like this:

| Where | What |
|---|---|
| Cloud server (Linux, Swift 5.9 or later) | Write all the code; build and test only `PadCore`, the pure logic |
| Mac | Build the app, grant the permissions, try everything that touches the trackpad, volume, brightness and video |

Don't claim that any of the Mac part works until it has been tried on the Mac.

## 1. What it must do

```
┌────────────────────────────────┐
│       slide: undo, redo        │
│                                │
│   brightness          volume   │
│    up / down         up / down │
│                                │
│             normal             │
│                                │
│    slide: move in the video    │
│   tap: previous, play, next    │
└────────────────────────────────┘
```

- **Right edge, up/down:** volume.
- **Left edge, up/down:** brightness of the built-in display.
- **Bottom edge, right/left:** forward and back in the video.
- **Top edge, right/left:** redo and undo in the app in the foreground.
- **Bottom edge, short tap:** left third = previous track, middle = play/pause, right third = next track.
- **Center, and gestures with two or more fingers:** normal macOS behavior.
- The sliders are **relative**: they start from the current value, with no jump when the finger lands.
- While a slider is in use the pointer stays still and clicks don't go through.
- Small on-screen indicator: a percentage for volume and brightness, `12:40 / 38:00` for video.
- A light haptic tick at every step.
- Menu bar app only (no Dock icon), with two items: enable/disable and quit.

**Out of scope:** other buttons, drawing shapes, per-app layouts, a settings screen, licenses, automatic updates, face unlock.

**Originality:** the behavior is inspired by ZincWolf Trackpad, but the code must be written from scratch. Don't decompile their app, and don't copy its code, graphics, text, name or icon.

## 2. What has already been tried

Apple Silicon Mac, macOS 27.3, Swift 6.1.2, Command Line Tools only (no Xcode).

| Test | Result |
|---|---|
| Reading fingers with `MultitouchSupport` | **Works.** 600 frames in 20 s, up to 3 fingers, coordinates between 0 and 1 |
| Reading and changing brightness with `DisplayServices` | **Works.** 1.0 → 0.85 → 1.0 |
| Reading the video position with `MediaRemote` from a Swift executable | **Doesn't work.** Empty response |
| Reading the video position with `MediaRemote` through `osascript` | **Works.** Duration and position in the right format |
| **Moving** the video | **To be tried** |
| Holding the pointer, volume, haptic tick, indicator | **To be tried** |

`MultitouchSupport`, `DisplayServices` and `MediaRemote` are private Apple frameworks: a macOS update can break them. Load them with `dlopen`/`dlsym`; if a symbol is missing, disable only that slider and don't let the app quit.

## 3. Structure

Swift Package with `swift-tools-version: 5.9`. The `TrackpadPad` target must be declared only on macOS (`#if os(macOS)` in `Package.swift`), so the package builds on Linux.

```
Package.swift
Sources/PadCore/          pure logic, no Apple framework imports
  Zones.swift             from coordinates to zone
  PadSession.swift        state machine: idle → armed → slider active
  SliderMath.swift        finger movement → change in value
Sources/TrackpadPad/      macOS only
  main.swift              startup, menu bar icon
  TouchReader.swift       MultitouchSupport
  KeyAndPointer.swift     right ⌘ key, holding the pointer
  Volume.swift            CoreAudio
  Brightness.swift        DisplayServices
  MediaKey.swift          previous, play/pause and next keys
  History.swift           undo and redo
  VideoSeek.swift         real position, with arrow keys as a fallback
  HUD.swift               on-screen indicator
Tests/PadCoreTests/
scripts/make-app.sh       creates and signs TrackpadPad.app
```

## 4. Logic (`PadCore`)

Normalized coordinates, with `x` going left to right. `y` is assumed to grow from bottom to top: **check this on the Mac**.

Starting values, to be kept as constants in a single place and tuned by hand:

| Constant | Value |
|---|---|
| Left strip | `x < 0.12` |
| Right strip | `x > 0.88` |
| Bottom strip | `y < 0.15` |
| Top strip | `y > 0.85` |
| Minimum movement to activate a slider | `0.02` |
| Volume and brightness | full height = 100% |
| Video | full width = 120 seconds |
| Undo and redo | one step every `0.05` of travel |
| Longest tap | 0.3 seconds |

Rules:

1. The zone is decided **when the finger lands** and doesn't change until it lifts.
2. In the corners the first direction decides: horizontal = video at the bottom or undo/redo at the top, vertical = volume or brightness.
3. If the finger starts in the center, the app does nothing until it lifts.
4. If a second finger arrives, the slider is canceled and doesn't start again until all fingers have lifted.
5. If another key is pressed while the right ⌘ is held (⌘C, for example), the app stays inactive until ⌘ is released.
6. When ⌘ is released everything goes back to normal at once, even with the finger still down.
7. Values stay between 0 and 1; the video stays between 0 and its duration.
8. A finger that lands on the bottom edge and lifts within 0.3 seconds without moving is a tap. A second finger, another key or releasing ⌘ cancels it.
9. After a finger lands on an edge, clicks are blocked until ⌘ is released or the trackpad is used normally.

Write a test for each of these rules. They run on the server with `swift test`.

## 5. macOS part

### Fingers

Tested code (reads the first finger only):

```swift
typealias FrameCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32

let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)
// MTDeviceCreateDefault:           () -> UnsafeMutableRawPointer?
// MTRegisterContactFrameCallback:  (UnsafeMutableRawPointer, FrameCallback) -> Void
// MTDeviceStart:                   (UnsafeMutableRawPointer, Int32) -> Int32     second argument 0; returns 0 if ok
// MTDeviceStop:                    (UnsafeMutableRawPointer) -> Int32

// In the callback: (device, data, fingerCount, timestamp, frame)
let x = data.load(fromByteOffset: 32, as: Float.self)
let y = data.load(fromByteOffset: 36, as: Float.self)
```

- The finger count is the third argument, and it is enough for rules 3 and 4. Don't read the data of the other fingers: the size of each element hasn't been verified.
- The callback can arrive on another thread: hand the data over to the main thread.
- Recreate the device after the Mac sleeps (`NSWorkspace.didWakeNotification`).

### Key and pointer

- An active `CGEvent.tapCreate`, on `flagsChanged`, `keyDown`, mouse movement and clicks.
- Right ⌘ = key code `54` (the left one is `55`). React only to the right one.
- With a slider active, drop movement and clicks. If the pointer moves anyway, try `CGAssociateMouseAndMouseCursorPosition(0)`, which must **always** be set back to `1` on release, on quit and on error.
- If macOS disables the tap (`tapDisabledByTimeout`), enable it again.

### Brightness

Tested:

```swift
// /System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices
// DisplayServicesGetBrightness: (UInt32, UnsafeMutablePointer<Float>) -> Int32
// DisplayServicesSetBrightness: (UInt32, Float) -> Int32
// Values 0...1, returns 0 if ok
```

Use the built-in display (`CGDisplayIsBuiltin`), not the main one. External monitors are out of scope.

### Volume

CoreAudio, default output device, property `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`. If the output doesn't allow volume control (this happens with HDMI), say so in the indicator and do nothing else. When raising the volume, unmute.

### Video

**First choice: real position.** Direct access from the app gets no response, so go through `osascript`. Tested read:

```javascript
// osascript -l JavaScript nowplaying.js
ObjC.import('Foundation');
$.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
function run() {
  const R = $.NSClassFromString('MRNowPlayingRequest');
  const item = R.localNowPlayingItem;
  if (!item || item.isNil()) return 'none';
  const info = item.nowPlayingInfo;
  const get = k => { const v = info.valueForKey(k); return v.isNil() ? 'none' : String(ObjC.unwrap(v.description)); };
  return [get('kMRMediaRemoteNowPlayingInfoDuration'),
          get('kMRMediaRemoteNowPlayingInfoElapsedTime'),
          get('kMRMediaRemoteNowPlayingInfoPlaybackRate')].join(' ');
}
```

- To move the video, try `MRMediaRemoteSetElapsedTime(Double)`: the symbol exists, but it has never been called. Try it from the app first, then from `osascript`.
- The position read can be out of date if the video is playing: compare it with the `kMRMediaRemoteNowPlayingInfoTimestamp` field, if present.
- Read the position when the finger lands. Update the indicator continuously, but send the seek at most about 5 times per second, plus one last time when the finger lifts.

**Fallback: arrow keys.** If the position isn't available or the seek has no effect, send ← (code `123`) or → (code `124`) for every `0.05` of travel. **Clear the event's modifiers** (`event.flags = []`): ⌘ is held down, and ⌘← in the browser goes back to the previous page. In this case the video must be in the foreground. Events generated by the app must be marked (`eventSourceUserData`), otherwise they trigger rule 5.

**Buttons.** They send the keyboard's media keys: previous, play/pause, next.

### Undo and redo

⌘Z and ⌘⇧Z, marked like the arrow keys so they don't trigger rule 5. Look up the key code of Z in the current keyboard layout: on a French keyboard the US Z key is W, and ⌘W closes the window. If it isn't found, do nothing.

### Indicator and haptic tick

- Borderless, non-activating `NSPanel` that lets clicks through, bottom center, visible in full screen too. It must never take focus away from the video.
- `NSHapticFeedbackManager.defaultPerformer`, one tick every 5%. If it can't be felt with the app in the background, leave it out.

## 6. Permissions and signing

- The app needs permission to control the Mac. It is called **Accessibility** up to macOS 26 and, according to ZincWolf's guide, **System & App Protection Override** from macOS 27.3 (System Settings → Privacy & Security). There you add the app with `+` and then choose "Override System Protections".
- It is a very broad permission. **If the Mac belongs to a company, ask IT first.**
- No permission for camera, microphone or network. The app doesn't save or send anything.
- `Info.plist` with `LSUIElement = true`.
- For local use an ad hoc signature is enough (`codesign -s -`), but macOS may ask for the permission again after every rebuild. A local self-signed certificate avoids the problem.

## 7. Order of work

| Step | Where | Done when |
|---|---|---|
| 1. `PadCore` and tests | Server | `swift test` passes, with a test for every rule in section 4 |
| 2. macOS code and `make-app.sh` | Server | Written; the build is checked in step 3 |
| 3. Build | Mac | The app starts and appears in the menu bar |
| 4. Trying the video seek | Mac | We know whether the real position works or the arrow keys are needed |
| 5. Volume and brightness | Mac | They follow the finger, with no jumps |
| 6. Video | Mac | Works on YouTube in Safari and Chrome |
| 7. Tuning the strips | Mac | No accidental activation in 10 minutes of normal use |

## 8. Final check on the Mac

- [ ] Without the right ⌘ the trackpad behaves exactly as before.
- [ ] ⌘C, ⌘V and ⌘Tab work with both ⌘ keys.
- [ ] Two-finger scrolling and pinch work even with the right ⌘ held.
- [ ] The pointer is free again after every release, even when quitting the app mid-gesture.
- [ ] With no video open, the bottom edge does no harm.
- [ ] After the Mac sleeps and wakes, the sliders still work.
- [ ] With the arrow-key fallback, the browser never changes page.
