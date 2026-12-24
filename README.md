<img src="assets/logo.svg" width="128" alt="Trackpad Pad logo: a trackpad whose three sliders make a smiling face">

# Trackpad Pad

Hold the **right ⌘** key and the edges of your Mac's trackpad become sliders. Let go and the trackpad is back to normal.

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

- **Top edge, left and right:** undo and redo, step by step, in the app you're using
- **Right edge, up and down:** volume
- **Left edge, up and down:** brightness of the Mac's own display
- **Bottom edge, left and right:** back and forward in the video
- **Bottom edge, quick tap:** previous track on the left, play/pause in the middle, next track on the right

Use one finger. Press ⌘ first, then put your finger down.

The top edge sends ⌘Z and ⌘⇧Z, so it works in apps that use those shortcuts. As with any undo, if you change something after going back, you usually can't go forward again.

## Before you install it

**This is an early version, made for personal use.** The gesture logic has its own tests, but real-world use is still being tried out, so some things may not work.

**It asks for a very broad permission.** It needs it to notice the right ⌘ key and to hold the pointer still while you use a slider. macOS doesn't offer a smaller permission for this, so it will warn you that the app can read everything you type and control your whole Mac. The app doesn't save anything and doesn't use the network. All the code is here, so you can check it before you trust it. If your Mac belongs to your company, ask IT first.

**A macOS update can break it**, because it uses parts of the system that Apple doesn't document.

I have only built it on an Apple Silicon Mac with macOS 27.3. Other versions are untested.

## Install

There is no ready-made app to download: you build it on your own Mac, from Terminal.

1. Install Apple's command line tools, if you don't have them yet:

   ```
   xcode-select --install
   ```

2. Download and build (it takes a minute or two):

   ```
   git clone https://github.com/lai00guo/trackpad-pad.git
   cd trackpad-pad
   scripts/make-app.sh
   open TrackpadPad.app
   ```

3. Give it the permission in **System Settings → Privacy & Security → System & App Protection Override** (called **Accessibility** up to macOS 26). If the app isn't in the list, add it with `+`.

4. Click the sliders icon in the menu bar and choose **Enabled**. If you see "Permission missing", quit the app and open it again.

If you rebuild it, macOS may ask for the permission again.

## Turn it off or remove it

You can disable it or quit from the menu bar icon. To remove it completely, delete the folder and remove the app from the same permissions page.

## If you want to change it

- `Sources/PadCore`: the gesture logic. The values to tune, such as the width of the edges, are in `Zones.swift`.
- `Sources/TrackpadPad`: the part that talks to macOS.
- `swift test` runs the tests.
- [SPEC.md](SPEC.md) is the project document the app was built from.

The idea comes from ZincWolf Trackpad. The code is written from scratch.
