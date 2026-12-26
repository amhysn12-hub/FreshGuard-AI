<p align="center">
  <img src="frontend/assets/images/logo/fresh_guard_original.jpeg" width="200" alt="Fresh Guard AI">
</p>

# FreshGuard AI

Fresh Guard is a bilingual Android prototype for traders who ship and receive fresh produce. A trader can browse offers and follow banana and apple shipments from dispatch to delivery. The project aims to bring computer vision into cold-chain monitoring.

**Current release:** Flutter interface with in-memory demo accounts and sample shipment data. Temperatures, routes, prices, and progress are illustrative. No live camera, refrigeration control, or model inference is connected.

## Try the demo

1. Choose Arabic or English on the sign-in screen.
2. Select **Create Account** and complete the personal, business, and security steps using fictional details. Use a unique test password. Accounts disappear when the app process ends.
3. Sign in with the registered email or phone number. For numbers outside Jordan, include the international calling code.
4. Open **My shipments** from the home card or bottom navigation. Switch between **Exports** and **Imports** to compare traders, shipment IDs, routes, and status. The same sample shipments appear for every demo account.

Shipment details, publishing, alerts, account settings, and password recovery are placeholders. Identity and business registration checks only validate input formats.

## Run on Android

The prototype was tested with Flutter 3.47.7, Dart 3.13.5, and an Android 16 emulator. Install Flutter with Android tooling and start an emulator or connect an Android device.

```sh
git clone https://github.com/amhysn12-hub/FreshGuard-AI.git
cd FreshGuard-AI/frontend
flutter pub get
flutter analyze
flutter devices
flutter run
```

If Flutter lists multiple targets, select the Android device. No backend or API key is needed for the demo.

## Repository layout

| Directory | Contents |
| --- | --- |
| [frontend](frontend) | Flutter app, Arabic and English strings, Cairo font, and sample images |
| [frontend/lib/src/features](frontend/lib/src/features) | Registration, sign-in, home feed, and shipment views |
| [backend](backend) | Reserved for the planned FastAPI and PostgreSQL service |
| [ai](ai) | Reserved for fruit segmentation, tracking, and classification |
| [simulation](simulation) | Reserved for video-based shipment simulations |
| [docs](docs) | Reserved for project documentation |

## Planned work

- Connect traders and shipments to a persistent backend with account-level access controls.
- Use test videos to track visible fruit and classify banana ripeness and apple condition.
- Simulate a three-day trip in two minutes and display trends, alerts, and a final report.

Training datasets and model weights are outside this repository. The bundled Cairo font includes its [Open Font License](frontend/assets/fonts/OFL.txt).
