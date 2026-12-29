<p align="center"><img src="frontend/assets/images/logo/fresh_guard_original.jpeg" width="190" alt="FreshGuard AI"></p>

# Fresh Guard AI

**Graduation report (2026/2027) | January 2027**  
[Download PDF](docs/report/Fresh_Guard_AI_Final.pdf) | [Download Word](docs/report/Fresh_Guard_AI_Final.docx)

**A bilingual Android prototype for produce trading and simulated cold-chain monitoring.**

A trader can publish an export offer, request another trader’s shipment and follow an accepted shipment from dispatch to delivery. Both traders see the same monitoring session. A two-minute demonstration represents a 72-hour journey with 25 observations. The system uses simulated scenes and real model inference. It has no physical camera feed, temperature sensor or refrigeration actuator.

[دليل الفريق بالعربي](docs/team-ar.md) · [Setup](#run-the-demo) · [Architecture](docs/architecture) · [Database and ERD](docs/database) · [HTTP API](docs/api) · [Results](docs/scientific) · [Tests](docs/testing)

| Sign in | Temperature history | Cooling decision |
|:--:|:--:|:--:|
| <img src="docs/screenshots/login.png" width="205" alt="Arabic sign in"> | <img src="docs/screenshots/temperature-en.png" width="205" alt="Simulated air and target temperatures"> | <img src="docs/6G/SCIENCE_detail_ar.png" width="205" alt="Weighted cooling factors in Arabic"> |

## What the demo shows

- One account can buy and sell. Registration checks synthetic national and business records. There is no live government verification or OTP service.
- Offers last 48 hours. Drafts stay in memory. Offers, requests, decisions, notifications, shipment events and monitoring records persist in PostgreSQL.
- The seller accepts or rejects a request. Approval reserves the offer and creates a shipment for both parties. The seller can dispatch early. Scheduled dispatch follows midnight in Amman.
- Banana monitoring estimates visible ripeness, proposes cooling targets and plots simulated air temperature. Apple monitoring highlights visual signs for review. A missing metric is unavailable, never a measured zero.
- Counts describe visible fruit in one frame. The same fruit can appear many times. Do not sum frame counts or infer disease transmission or food safety.

## Run the demo

Use a Windows development machine with Git, Python 3.12, PostgreSQL 18, Flutter and an Android emulator. Open PowerShell at the repository root.

1. Install the Flutter dependencies first with the [Android guide](frontend/README.md).
2. Set up the dedicated [AI environment](ai/README.md) and download runtime assets. Training data is optional.
3. Follow the [database and server setup](backend/README.md) on an empty, dedicated PostgreSQL installation. Keep the API running.
4. Start Flutter, register two distinct synthetic traders from the [demo workbook](docs/outputs/phase-5b/FreshGuard-Registry.xlsx) and follow the [walkthrough](docs/screenshots).
5. Use [verification steps](docs/testing) for a fresh installation. Review [known limitations](docs/scientific#limits) before reporting results.

## Download centre

Source archives and Git clones omit large files. Run the following **from the repository root** using the AI Python environment.

```powershell
python ai/download.py --group runtime --list
python ai/download.py --group runtime
```

| Collection | Contents | Integrity |
|---|---|---|
| [Training data and classifiers](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-5g-report) | 33 ZIP files, about 1.75 GB | [Manifest](ai/assets.json) |
| [Simulation media and segmentation](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-11-simulation) | Five MP4s and two PT files, about 1.72 GB | [Manifest](ai/simulation_assets.json) |

The runtime subset uses nine files from those collections. For all 40 use `python ai/download.py --group all`. The [AI guide](ai/README.md) explains dataset layouts, source attribution and checkpoint selection.

## Repository map

| Location | Start here |
|---|---|
| [frontend](frontend) | Flutter client, localization, state synchronization, Android discovery and tests |
| [backend](backend) | FastAPI, PostgreSQL migrations, local gateway and monitoring queue |
| [ai/worker](ai/worker) | Inference bridge, scene rendering, thermal simulation and apple analysis |
| [ai/apple](ai/apple) and [ai/banana](ai/banana) | Training notebooks, experiment outputs and scenario assets |
| [docs](docs) | [Report evidence](docs/scientific), [OpenAPI JSON](docs/api/openapi.json), [schema](docs/database) and [screenshots](docs/screenshots) |

See the [change log](CHANGELOG.md). The signed Android build, private signing material, real account data and database dumps are excluded. The bundled Cairo font includes its [Open Font License](frontend/assets/fonts/OFL.txt). Dataset attribution and upstream model terms are described in the AI guide.
