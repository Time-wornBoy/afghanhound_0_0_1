# Android release validation

Run from the repository root with one unlocked USB-debugging device connected:

```powershell
& .\scripts\Validate-Release.ps1
```

Use `-Str_DeviceID <adb-device-id>` when multiple devices are connected.
Flutter and Android SDK paths are read from `android/local.properties`.

For the stability patch, also validate native attendance persistence, ten camera
restarts, three Home/return cycles, three screen-off/wake cycles, and a five-minute
camera/ML Kit soak with periodic synthetic three-model inference:

```powershell
& .\scripts\Validate-Release.ps1 -Str_DeviceID <adb-device-id> -Stability -Int_SoakSeconds 300
```

Notify the device owner before running this mode: it intentionally switches the
tablet screen and turns it off/on. A secure lock screen may require the owner to
unlock it. This uses only the separately verified `.securitytest` package, saves
no camera frames, and stops the test app when finished. The lifecycle harness
uses the production camera controller and native services; it does not validate
the full consent/advertising UI or real-person matching accuracy. Logs distinguish
actual OS lifecycle callbacks from the host's requested actions. The soak is a
bounded test, not an overnight endurance or memory-leak certification.

The script runs the existing unit/widget tests, then builds a release APK for
`integration_test/release_validation_test.dart` with the production R8 rules.
It checks the APK package name before installing the separate
`com.application.ddakgeuntwae.securitytest` app. It does not uninstall or replace
the attendance app. A signature mismatch stops the script instead of uninstalling.
Before installation, it also checks the R8 mapping for required WorkManager,
ML Kit and ONNX Runtime constructors. Missing constructors stop validation early.

Device checks cover all three model outputs, secure storage, encrypted database
migration/reopening and invalid keys, and three camera open/process/close cycles
using ML Kit. Camera permission is granted only to the test app. Frames are not
saved. A run-specific PASS marker is required; a crash, failure or timeout fails
validation. Logs and the isolated APK are saved under `build/release-validation/`.

This test cannot measure face-matching accuracy, live advertising behavior or all
activity lifecycle races. After it passes, use the normal version-13 app to check:

1. Register a consenting test user's face and recognize it again.
2. Record check-in/check-out; restart the app and confirm records remain.
3. Open settings and return; background and resume the app several times.
4. Check camera permission denial and retry, and verify the app works offline.

Only after these checks pass, build the actual app bundle with an explicit main
target. Test APKs must never be uploaded as the attendance app:

```powershell
& 'D:\Dev\000_Repository\flutter\bin\flutter.bat' build appbundle --release --target=lib/main.dart --android-project-arg=securityTest=false
```

Upload `build/app/outputs/bundle/release/app-release.aab` to the internal track and
confirm its version code is 13. Verify installation and recognition once more
through Play, whose signing and split packaging differ from a local APK.
