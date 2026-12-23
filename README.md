# open_on_wake

Opens your app by itself when the device is switched on. The user can still leave the app; this is
no kiosk lock.

## Install
```sh
flutter pub add open_on_wake
```
```dart
import 'package:open_on_wake/open_on_wake.dart';
```

## Quick start
```dart
final status = await OpenOnWake.status();
if (!status.supported) return const SizedBox(); // iOS, web: hide the switch

final on = await OpenOnWake.enable(text: 'Opens when the TV is switched on'); // false: not possible
if (!status.allowed) await OpenOnWake.requestPermission(); // "display over other apps"
await OpenOnWake.disable();
```

## Platforms
| | After a start | After standby | Has to be allowed |
|---|---|---|---|
| Android 7+ (TV, box, tablet, phone, car) | ✓ | ✓ comes to the front | "display over other apps" (Android 10+) |
| macOS 13+ | ✓ at login | ✓ comes to the front | no; the user can switch it off |
| Windows | ✓ at sign-in | the app is as it was | no; the user can switch it off |
| Linux (GNOME, KDE, Xfce, Cinnamon) | ✓ at login | the app is as it was | no; the user can switch it off |
| iOS, web | builds and runs; `supported` is false | – | not possible: no app may open itself |

Nothing to add to your manifest. Off until you call `enable`. A computer has to log in by itself, or
the app opens after somebody did. Flatpak and Snap apps cannot use the Linux way.

## Android, optional, in your manifest's `<application>`
```xml
<!-- On without asking on televisions (phones stay off). -->
<meta-data android:name="dev.recepteksi.open_on_wake.DEFAULT" android:value="tv" />
<!-- Moving an app over: the "file/key" of its own old boolean setting, used until enable or disable. -->
<meta-data android:name="dev.recepteksi.open_on_wake.IMPORT" android:value="my_prefs/autoStart" />
<!-- Open again after an update the app made itself: "file/key" flags set just before it. -->
<meta-data android:name="dev.recepteksi.open_on_wake.AFTER_UPDATE" android:value="self_update/updating" />
```
These are read natively, because after an update Android starts the app's receivers, not its Dart code.

**Home mode**, for firmware that blocks everything else (`HomeMode.set`, `HomeMode.leave`):
```xml
<activity-alias android:name=".HomeAlias" android:targetActivity=".MainActivity"
    android:enabled="false" android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.HOME" />
        <category android:name="android.intent.category.DEFAULT" />
    </intent-filter>
</activity-alias>
```

## Know before use
- A foreground service listens for the screen, so Android shows a quiet notification. It has no timer
  and no polling.
- Android 10 and later open an app from the background only with "display over other apps". Some TVs
  hide that page; `requestPermission` answers false when there is none.
- Google Play asks you to explain the *special use* foreground service.
- Firmware with its own "auto start" list may block it until the user allows the app there.
- Every time the screen comes on the app opens, so it is not for phones in daily use.

## Tested
Every push runs all tests on Linux, Windows, macOS, a browser and Android 7 to 16, and fails when a line of
Dart, Kotlin or Swift was not run. (Browser code cannot be measured; it has a test for each way through it.)
Also by hand: TV emulators with Android 7 to 17 (opening after standby) and macOS. In the tests a Mac's login items are
a stand-in. Not yet on a real TV by this package; it is new, please report what you see.

## Example
[`example/`](example) is a small app to run and copy from.

## Licence
MIT
