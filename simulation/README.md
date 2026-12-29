# Simulation index

Run the scenarios through the [shipment walkthrough](../docs/screenshots) or the [accelerated integration test](../docs/testing). Install `python ai/download.py --group runtime` from the repository root before either path. Do not put MP4s in this index directory.

| Product | Assets and generation | Playback and measurements |
|---|---|---|
| Banana | [Scene inputs](../ai/banana/simulation) and [dynamic renderer](../ai/worker/dynamic_scene.py) | [Thermal traces](../docs/6G) and [scene overview](../ai/worker/tests/thermal_reports/overview.png) |
| Apple | [Mixed scene development](../ai/apple/simulation/mixed/v4) and [playback code](../ai/worker/apple_processor.py) | [Final policy results](../ai/apple/phase7g/report.json) and [validation](../ai/apple/phase7g/README.md) |

The two video_summary.csv fixtures under apple/simulation use the earlier 0.70 confidence threshold. They support a regression check. Cite the [0.75 final readings](../docs/scientific) for the application. The historical still generator needs the processed apple test set and Arial. It writes experiment outputs and is unnecessary for running a shipment.
