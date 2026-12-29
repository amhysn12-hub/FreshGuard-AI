# Release verification

Use a disposable checkout. The following commands assume the [Android](../../frontend/README.md), [backend](../../backend/README.md) and [AI](../../ai/README.md) environments are installed and the runtime group is present.

## Reproduce in PowerShell

```powershell
cd frontend
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub -r expanded
cd ../backend
.\.venv\Scripts\python.exe -B verify_release.py
cd ../ai
.\.venv\Scripts\python.exe -B -m unittest test_download
.\.venv\Scripts\python.exe -B -m unittest discover -s worker/tests
.\.venv\Scripts\python.exe -B -m worker.tests.integration_7h
cd apple/phase7g
..\..\.venv\Scripts\python.exe -B -m unittest test_engine
```

The [backend check](../../backend/verify_release.py) uses Windows PostgreSQL 18 binaries. Set FG_PG_BIN to the PostgreSQL bin directory if needed. It initializes a disposable cluster, chooses loopback ports, applies the migrations, tests HTTP health and the published OpenAPI schema, runs pytest and stops the cluster. It does not require a live application database. Run as a normal user. The concurrency suite uses its own temporary schema.

The bridge test runs inference at compute speed with no wait for wall-clock playback. It sends malformed messages, runs five scenarios and repeats the mixed apple scenario. Each trip checks the 25 frame positions, decoded frames, counts and product-specific fields. The apple check compares with saved readings and the final report. The optional FG_WRITE_TEST_REPORTS=1 setting overwrites experiment JSON files. Leave it unset for verification.

## Release checks on Windows

| Check | Observed |
|---|---|
| Dependency resolution | Flutter lockfile resolved. Clean backend virtual environment passed pip check. Existing Python 3.12 AI environment matched runtime pins. |
| PostgreSQL | Installed through 0012_profile. Repeat installation refused. 418 ordinary tests and seven concurrency tests passed. |
| Flutter | Analysis clean. 83 tests passed, one conditional TLS test skipped in the default run. |
| Discovery | Separate Windows test with a temporary installation CA passed both cases, including TLS address changes and QR recovery on loopback. |
| Worker | 41 worker unit tests, three download tests and six apple policy tests passed. |
| End-to-end inference bridge | Six accelerated trips, 150 observations. All three banana trips used dynamic mode. Both apple clips used replay. |

The Windows discovery case can be run from frontend after provisioning a dedicated test identity as described in the [gateway guide](../../backend/README.md#physical-device-gateway). Use the CA from that same identity.

```powershell
$ca = [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:LOCALAPPDATA/FreshGuard/lan/discovery/ca.pem"))
flutter test --no-pub --dart-define=FRESH_GUARD_API=https://freshguard.local:8443 "--dart-define=FRESH_GUARD_CA=$ca" test/lan_discovery_test.dart
```

The live two-phone switch to a second physical Wi-Fi network was deferred. These checks do not establish field performance or a fully clean GPU driver installation. No model was trained during release verification.
