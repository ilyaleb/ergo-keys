# ErgoKeys

A small macOS menu bar app that gives the extra keys on the Microsoft Natural
Ergonomic Keyboard 4000 something to do.

| Key | Default action |
|---|---|
| Favorites 1–5 | Open a URL in Chrome |
| Mail | Open a URL in Chrome (Gmail) |
| Calculator | Open Calculator |
| Zoom rocker up / down | Act as the Fn/Globe key while held |
| Home, Search, Back, Forward, Favorites (star) | Nothing (set them in Settings) |

## Set up the keyboard in macOS first

These steps are in macOS itself and don't need ErgoKeys. They're based on David
Röthlisberger's article
[The Microsoft Natural Ergonomic Keyboard 4000 on OS X](https://david.rothlis.net/keyboards/microsoft_natural_osx/)
(2011), with the menu names updated for current macOS.

### Swap Option and Command

The Microsoft keyboard has the Windows key (macOS treats it as Command) next to
the space bar and Alt (Option) one key further out. Apple keyboards have them
the other way round. Swap them so Command is where your thumb expects it:

1. Open **System Settings › Keyboard**.
2. Click **Keyboard Shortcuts…**, then **Modifier Keys** in the sidebar.
3. In **Select keyboard**, choose **Natural® Ergonomic Keyboard 4000**.
4. Set **Option (⌥) key** to **⌘ Command**.
5. Set **Command (⌘) key** to **⌥ Option**.
6. Click **Done**.

The setting applies only to this keyboard, so a MacBook's built-in keyboard
keeps its normal layout. In the same panel you can also set **Caps Lock** to
**Control** if you like.

### Other tips from the article

- **Don't install Microsoft's keyboard drivers.** The swap above is built into
  macOS. The old drivers caused problems, such as remaps being lost at restart.
- **F Lock** must be on for F1–F12 to work as function keys. Its state is kept
  even after a restart.
- **Home and End** scroll to the top and bottom of the page, as on Apple
  keyboards, not to the start and end of the line.

## Build and install

Needs macOS 15+ and the Xcode Command Line Tools.

```bash
./build.sh install
```

This builds `build/ErgoKeys.app`, copies it to `~/Applications` and starts it.
A keyboard icon appears in the menu bar.

On first start macOS asks for **Input Monitoring** permission. Allow it in
System Settings › Privacy & Security › Input Monitoring. The app notices the
change by itself within a couple of seconds.

The build is ad-hoc signed, and macOS links the permission to the signature. After
a rebuild you may need to remove ErgoKeys from the Input Monitoring list and add it
again. With a code-signing certificate you can avoid that:
`SIGN_IDENTITY="Your Cert Name" ./build.sh install`.

## Configure

Menu bar icon › **Settings…** lets you pick an action per key: open a URL, open
an app, act as Fn, or nothing. Changes save immediately to
`~/Library/Application Support/ErgoKeys/config.json`, which you can also edit by
hand (restart the app afterwards).

`browserBundleID` picks the browser for URLs (`com.google.Chrome` by default).

If a key does nothing, press it and look at **Last key** in the menu. It shows
the raw HID code (`page:usage = value`) the keyboard sent. Normal typing is never
shown or logged.

## How it works

- **Reading keys** (`HIDListener.swift`): IOKit `IOHIDManager` opens the keyboard
  (vendor `0x045E`, product `0x00DB`) without taking it over. Most extra keys are
  standard media codes on the consumer page `0x0C` (Calculator `0x192`, Mail
  `0x18A`, zoom `0x22D`/`0x22E`, …). Favorites 1–5 are Microsoft-only: one value
  at `0xFF00:0xFF05` in which each key is a bit (`0x01`…`0x10`).
- **Actions** (`ActionRunner.swift`): `NSWorkspace` opens URLs in the chosen
  browser and launches apps.
- **Fn** (`KeyRemapper.swift`): a program can't fake the Fn/Globe key, so the app
  uses macOS's own key remapping (`/usr/bin/hidutil`) for this keyboard only,
  mapping the bound keys to Apple's Fn key (`0xFF00000003`). The mapping is set
  again when the keyboard is reconnected, and removed when the app quits. Only
  keys with real key codes can be Fn, so Favorites 1–5 can't.

## License

[MIT](LICENSE) © 2026 Ilya Lebedev
