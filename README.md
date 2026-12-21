<p align="center"><img src="assets/branding/logo.png" width="128" alt="Zephyr Pad"></p>

<h1 align="center">Zephyr Pad</h1>

<p align="center">Turn an Android phone into a low-latency Bluetooth gamepad.<br>
On Windows it shows up as an <b>Xbox controller (XInput)</b>. Nothing to install on the PC.</p>

## How it works

The app (Flutter + Kotlin) makes the phone behave like a Bluetooth gamepad. There are two modes:

| Mode | Transport | Use it for |
|---|---|---|
| **Windows · Xbox** | Bluetooth LE (HID over GATT) | Windows 10/11 PCs. The app sends the PnP ID of an Xbox Wireless Controller, so Windows loads its native XInput driver. |
| **Android / outros** | Classic Bluetooth (HID Device profile) | Another phone, tablet, TV, Linux or Mac. Shows up as a generic HID gamepad. |

Latency: touches go straight from raw pointer events to the radio, and the native layer is "latest wins". If the radio is busy only the newest state is kept, so the queue never grows.

## Features

- Two **floating analog sticks**: the base appears where the thumb lands, inside a large touch area. A quick tap on the resting base is L3/R3. Can be turned off in the menu.
- Dedicated **L3 / R3** buttons, next to Back, Guide and Start
- 8-way D-pad, A/B/X/Y with sliding between buttons, LB/RB
- **Analog LT/RT triggers**: they follow **touch pressure** (once calibrated) or, on screens with no pressure sensor, where the finger is on the button (top = light, bottom = full). A haptic tick marks half and full travel.
- **Game rumble**: in Windows mode the game's Xbox rumble command makes the phone vibrate (the two Xbox motors are folded into one)
- Layout built for thumbs: everything sits in one bottom strip
- Real multitouch and optional touch haptics
- Customizable Bluetooth name (default: `Zephyr Pad - <phone name>`)
- Automatic reconnection to the last host

## Using it

1. Install the APK (`flutter build apk --release`) on Android 9 or newer.
2. Pick a mode. Tap "Nome visível" to change the Bluetooth name.
3. **Windows · Xbox**: Settings › Bluetooth & devices › Add device › Bluetooth, pick the controller name and accept the pairing on the phone.
   **Android / outros**: tap "Tornar visível", pair from the other device, then tap it in the list.
4. Changed mode or name? Remove the device on the host and pair again, because Windows keeps the layout of the first pairing.

In the menu (tap the status pill): touch haptics, game rumble, trigger calibration, floating sticks and disconnect.

### Trigger calibration

Menu › "Calibrar gatilhos". Rest a finger lightly, then press hard. The app learns the pressure range of your screen. If the phone reports no pressure, it says so and the triggers keep using finger position.

## Limitations

- Android only (it uses `BluetoothHidDevice` and the Android GATT server). Some vendors restrict Bluetooth features.
- Game rumble only exists in Windows (BLE) mode. In Android/outros mode the controller receives no host commands.
- Phones have one vibration motor. There are no PS5-style adaptive triggers, and "pressure" is touch pressure on the screen, which depends on the device reporting it. That is why there is a calibration step.
- Xbox mode reports the VID/PID of an Xbox controller so Windows enables XInput. Zephyr Pad is an independent project and is not affiliated with or endorsed by Microsoft.

## Tests

The end-to-end tests (`integration_test/`, one file per area, shared helpers in `integration_test/support/`) start the **real app** with isolated preferences and press its buttons with real touch gestures. Bluetooth is replaced by a fake stack (`FakeHidPlatform`) that records every native call and every HID report, and plays the other side (a PC connecting, dropping, a missing permission...). Reports are decoded the way Windows' XInput driver does, so a test reads like "pressing LB gives XInput `0x0100`". They cover:

- **Start-up**: advertised name and mode, unsupported phone, missing permission, Bluetooth off and recovery on resume, layout preview
- **Name**: default, custom, blank, "Padrão", the phone's original name, 40 character limit, kept after a restart
- **Modes**: Windows · Xbox vs Android / outros, restart of the link, device list order, discoverable and settings buttons, mode kept after a restart
- **Connection**: the controller opens when the PC connects, neutral report on connect, disconnect from the menu, PC drops the link, automatic reconnection (once per run, only if still paired)
- **Buttons**: every button as seen by XInput, face buttons (slide, chords), multitouch, no duplicate reports, touch haptics, generic 9-byte report in classic mode
- **D-pad**: all 8 directions as XInput and as a hat switch, dead zone, sliding
- **Sticks**: floating and fixed, deflection, XInput Y direction, unit circle, both sticks at once, L3/R3 taps
- **Triggers**: position mode, pressure mode, two fingers, noise filtering, haptic stops
- **Calibration**: learning the range, too-small range, no sensor, reset, used after a restart
- **Menu**: every switch and that it is remembered, fits small and large phones
- **Channel contract**: the method names and arguments the Kotlin side listens for

```bash
flutter test                                      # unit and widget tests
flutter test integration_test -d flutter-tester   # end-to-end, no phone needed
cd android && ./gradlew :app:testDebugUnitTest    # Kotlin: rumble report parsing
```

The end-to-end tests run headless on the PC and on CI, and never touch a real phone or its installed app. To run them on a connected device instead (this replaces the installed app and clears its data):

```bash
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/startup_test.dart
```

The Windows side of the button table was measured on a real PC: the app sent every report bit and `XInputGetState` was read back. The rumble parser is checked with writes captured from `XInputSetState`.

## Development

```bash
flutter pub get
flutter analyze
flutter build apk --release
flutter test tool/gen_icons_test.dart   # regenerate the icons
```

Layout of the code:

```
lib/
  app.dart, main.dart       app root (the service can be injected) and entry point
  hid/
    hid_platform.dart       native interface + the real Android channel implementation
    hid_service.dart        link state, saved settings, visible name
    report_codec.dart       pure encoders: Xbox One S (16 bytes) and generic (9 bytes)
    pad_state.dart          pad state, sends a report on every change
  ui/                       connect screen, controller screen, calibration, widgets/
android/app/src/main/kotlin/app/zephyr/zephyr_pad/
  HidBridge.kt              channels, classic HID, vibration
  BleHid.kt                 HID over GATT (Xbox mode)
  RumbleReport.kt           rumble report parser (plain Kotlin, unit tested)
integration_test/           end-to-end tests
```

## License

MIT. See [LICENSE](LICENSE).
