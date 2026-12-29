# Evidence for the report

## Classifiers and datasets

The [data guide](../../ai/README.md) distinguishes alternative layouts from independent observations. Report one evaluation split per fruit. The classifier score describes a labelled individual image. Segmentation can change the crop, reject a detection or produce an uncertain result.

| Fruit | Deployed classifier | Test images | Correct | Accuracy | Evidence |
|---|---|---:|---:|---:|---|
| Banana | MobileNetV3 Large | 830 | 806 | 97.11% | [Per-class recalls](../../ai/banana/transfer_checkpoints/mobilenet_v3_large_test_class_metrics.csv) |
| Apple | YOLO26n classification | 88 | 88 | 100% | [Test summary](../../ai/apple/saved_models/transfer/yolo26n_cls_test_summary.csv) |

Banana correct predictions are reconstructed by multiplying each class support by its recall, then rounding to the nearest integer. The four counts are 135, 266, 269 and 136. Do not average one-versus-rest accuracies. The separately evaluated banana YOLO model is a comparison. The 88-image apple sample is small. Neither test estimates performance on unseen trucks.

[Apple training notebooks](../../ai/apple/coding) · [Banana training notebooks](../../ai/banana/coding) · [Segmentation experiments](../../ai/segmentation) · [Classifier validation sweep](../validation6g.json)

## Time and scenario selection

A shipment number selects a scenario deterministically. A two-minute clip at 30 fps represents 72 simulated hours. Observe 0, 5, …, 120 seconds for 25 samples including both endpoints. The final replay frame is 3599. Segmentation runs again on every sample. Changes in counts can reflect visibility, filters and detection errors.

| Fruit | Remainder | Scenario | Primary evidence |
|---|---:|---|---|
| Banana modulo 3 | 0 | Preventive | [Trace](../6G/preventive.json) |
| Banana modulo 3 | 1 | Adaptive | [Trace](../6G/adaptive.json) |
| Banana modulo 3 | 2 | Emergency | [Trace](../6G/emergency.json) |
| Apple modulo 2 | 0 | Healthy | [Readings](../../ai/apple/phase7g/healthy_readings.csv) |
| Apple modulo 2 | 1 | Mixed | [Readings](../../ai/apple/phase7g/mixed_readings.csv) |

## Bananas

![Dynamic scenes at three points](../6G/scenes.jpg)

The default [dynamic pipeline](../../ai/worker/dynamic.py) generates the next observation using simulated conditions. The three MP4s provide fallback playback if initialization of the first dynamic observation fails. A recorded MP4 cannot respond to a cooling command.

The [risk model](../../ai/worker/thermal/risk_analyzer.py) combines maturity (40%), ripening speed (25%), green-life risk (20%) and fruit heat (15%). It rescales the weights over available factors and requires maturity to propose a target. The proposed target is **14 − 0.5 × clipped score** in °C. The [controller](../../ai/worker/thermal/decision_engine.py) can override this for heat or cold, wait for consistent direction, or hold the previous target. The displayed current air temperature is a simulated state, distinct from the target.

[Scientific rationale and citations in Arabic](../6G/Scientific-validation.md) · [Sensitivity analysis](../sensitivity6g.json) · [Calibration settings](../../ai/worker/thermal/config.py) · [MP4 verification](../../ai/banana/simulation/videos/final/verification.csv)

## Apples

![Apple journey comparison](../../ai/apple/phase7g/journeys.png)

[Segmentation](../../ai/apple/phase7g/inference.py) and [inspection policy](../../ai/apple/phase7g/engine.py) use a 0.15 detection threshold, geometry filters and 0.75 classification threshold. The suspected fraction uses classified fruit as its denominator. A valid observation requires at least 20 classified and at least 80% classified. Review and priority use 5% and 15% across two consecutive valid observations.

| Final sample | Visible | Healthy label | Anthracnose | Black Pox | Powdery Mildew | Uncertain | Suspected / classified |
|---|---:|---:|---:|---:|---:|---:|---:|
| Healthy | 100 | 95 | 0 | 0 | 0 | 5 | 0 / 95 |
| Mixed | 86 | 70 | 6 | 9 | 0 | 1 | 15 / 85 (17.65%) |

Use the [final report](../../ai/apple/phase7g/report.json) and its linked readings above. [Earlier visual development](../../ai/apple/simulation/mixed/v4/video_progress.png) illustrates symptom progression. These are synthetic visual cues. A suspected label cannot establish infection, transmission or safety. [References and limitations](../../ai/apple/phase7g/README.md) · [Policy sensitivity](../../ai/apple/phase7g/sensitivity.png)

## Limits

Five designed scenarios cannot establish generalization to field conditions. Replaying the same clip does not add an independent sample. The thermal coefficients and intervention rules are prototype assumptions. There is no refrigerated-truck trial, physical cooling control, independent fruit census or laboratory confirmation. The two products do not share the same outputs. Always distinguish held-out classifier results, simulated trajectories and engineering tests.
