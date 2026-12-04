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
| Keypad ( and ) (above the number pad) | Type ( and ) |
| Keypad ⌫ (above the number pad) | Backspace |

While you hold the zoom rocker, F1–F12 work like the Fn row on a Mac keyboard:

| Fn + | Action |
|---|---|
| F1 / F2 | Brightness down / up |
| F3 | Mission Control |
| F4 | Spotlight |
| F7 / F8 / F9 | Previous track / Play-pause / Next track |
| F10 / F11 / F12 | Mute / Volume down / Volume up |

F5 and F6 stay plain F-keys. F Lock must be on for this to work.

The rocker also works with the arrows and Backspace, like Fn on a Mac keyboard:

| Fn + | Action |
|---|---|
| ← / → | Home / End |
| ↑ / ↓ | Page Up / Page Down |
| Backspace | Delete forward (to the right), like the Delete key |

Shift still works with these (Shift + Fn + → selects to the end). With Control
held, the arrows stay arrows, so Fn + Control + arrows still arranges windows.
macOS's other Fn shortcuts, such as Fn + E for emoji or Fn + F for full screen,
work with the rocker without ErgoKeys' help.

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

On first start macOS asks for two permissions, both in System Settings › Privacy &
Security:

- **Input Monitoring**, to read the extra keys.
- **Accessibility**, for Fn + F1–F12. Without it everything else still works.

The app notices each permission by itself within a couple of seconds.

macOS links the permissions to the app's signature. Without a signing
certificate, each build gets a new ad-hoc signature, so after a rebuild you'd
have to remove ErgoKeys from both lists and add it again. To avoid that, create
a local signing certificate once:

```bash
./scripts/make-signing-cert.sh
```

It goes into its own keychain file (`~/Library/Keychains/ergokeys-signing.keychain-db`),
not your login keychain, and `build.sh` uses it automatically. Grant the
permissions once more after the first build signed with it; later rebuilds keep
them. To use a different certificate, set `SIGN_IDENTITY="Cert Name"`.



## Configure

Menu bar icon › **Settings…** lets you pick an action per key: open a URL, open
an app, type text, act as Fn, act as Backspace, or nothing. Changes save immediately to
`~/Library/Application Support/ErgoKeys/config.json`, which you can also edit by
hand (restart the app afterwards).

`browserBundleID` picks the browser for URLs (`com.google.Chrome` by default).
`fnLayer` turns the Fn layer (F-keys, arrows, Backspace) on or off (also in Settings).

The Fn/Globe key also does its own thing when pressed alone, set in System
Settings › Keyboard › **Press 🌐 key to**. If holding the rocker switches your
input language or opens the emoji picker, set that to **Do Nothing**.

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
  browser and launches apps. "Type text" sends the characters as keyboard input,
  so ( and ) come out right whatever input language is active (needs
  Accessibility).
- **Keys above the number pad**: the keyboard sends (, ) and ⌫ as keypad codes
  `0x07:0xB6`, `0xB7` and `0xBB`, which macOS ignores (= works on its own).
  ErgoKeys reads just these three codes from the keyboard page; it skips all
  other typing.
- **Fn and Backspace** (`KeyRemapper.swift`): a program can't fake the Fn/Globe
  key, so the app uses macOS's own key remapping (`/usr/bin/hidutil`) for this
  keyboard only, mapping the bound keys to Apple's Fn key (`0xFF00000003`) or to
  Backspace (`0x70000002A`), so they behave like real keys, auto-repeat included. The mapping is set
  again when the keyboard is reconnected, and removed when the app quits. Only
  keys with real key codes can be Fn, so Favorites 1–5 can't.
- **Fn + F1–F12, arrows and Backspace** (`FnLayer.swift`): macOS turns Fn + F-keys,
  arrows and Backspace into other keys inside the keyboard's own driver, and only
  when Fn is on the same device. On this keyboard the rocker and those keys are
  on two different USB interfaces, so macOS never combines them. ErgoKeys knows
  when the rocker is held from the raw HID input, and an event tap
  (`CGEventTap`, which needs Accessibility) replaces the key press: media keys
  are sent the way Apple keyboards send them, F3 opens Mission Control, F4
  presses ⌘Space, and arrows and Backspace become Home, End, Page Up, Page Down
  and forward delete.

## License

[MIT](LICENSE) © 2026 Ilya Lebedev
