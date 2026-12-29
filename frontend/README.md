# Android client

Tested with Flutter 3.47.7 and Dart 3.13.5 on Windows. Install the Android SDK and start an Android emulator through Android Studio. Run from `frontend` in PowerShell.

```powershell
flutter doctor
flutter pub get --enforce-lockfile
flutter devices
flutter analyze --no-pub
flutter test --no-pub -r expanded
```

Resolve packages **before** backend tests. Two cross-project tests inspect the generated Dart package configuration. Once the [API](../backend/README.md) is healthy on port 8000, run `flutter run` and choose the emulator. Debug builds use `http://10.0.2.2:8000`. This address belongs to the emulator.

## Physical Android devices

Use the same trusted local Wi-Fi as the Windows host. Client isolation, VPN routing or filtering discovery traffic may prevent access. The gateway uses HTTPS on 8443, mDNS and a LAN beacon. Its QR code provides a fallback. The [gateway setup](../backend/README.md#physical-device-gateway) must use the same CA as the installed app.

The existing maintainer build uses `./build_release.ps1` with a local PKCS12 key alias `freshguard`, a Windows-protected password and the installation CA. These inputs are intentionally absent. A new installation can test the gateway with a local debug build after provisioning its own identity.

```powershell
$ca = [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:LOCALAPPDATA/FreshGuard/lan/discovery/ca.pem"))
flutter run --dart-define=FRESH_GUARD_API=https://freshguard.local:8443 "--dart-define=FRESH_GUARD_CA=$ca"
```

Choose an Android test device without a differently signed installation. Replacing an app with a different signing key can lose local data. Rebuild when the trust anchor changes. A new laptop IP on the same supported network does not require recompilation. [Demo screens and flow](../docs/screenshots).
