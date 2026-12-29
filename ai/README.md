# AI runtime and report materials

## Run inference

Use a dedicated CPython 3.12 environment from the repository root. The backend and AI packages have different Pillow requirements. Keep them separate.

```powershell
py -3.12 -m venv ai/.venv
.\ai\.venv\Scripts\python.exe -m pip install torch==2.7.1 torchvision==0.22.1 --index-url https://download.pytorch.org/whl/cu126
.\ai\.venv\Scripts\python.exe -m pip install -r ai/requirements.txt
.\ai\.venv\Scripts\python.exe -m pip check
.\ai\.venv\Scripts\python.exe ai/download.py --group runtime
```

The demonstration environment used the cu126 wheels. On CPU-only machines use the CPU wheel index instead and expect different throughput. The [runtime requirements](requirements.txt) cover the worker and analysis tools. Training notebooks can require their own packages.

The runtime group selects two core classifier ZIPs plus the seven [simulation assets](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-11-simulation). The [simulation manifest](simulation_assets.json) gives sizes, hashes and installation paths. Keep the destination at its default for running the application. Use only the trusted project releases. With a custom cache, remove or move a corrupted cache entry before trying again. An unexpected existing destination is never silently replaced.

| Purpose | File relative to ai |
|---|---|
| Banana segmentation | `banana/simulation/weights/banana_seg_best.pt` |
| Banana classification | `banana/transfer_checkpoints/mobilenet_v3_large_best.pth` |
| Apple segmentation | `apple/experiment_7b/apple_seg_best.pt` |
| Apple classification | `apple/saved_models/transfer/yolo26n_cls_best.pth` |
| Banana fallback replays | `banana/simulation/videos/final/` |
| Apple replays | `apple/simulation/healthy/` and `apple/simulation/mixed/v4/` |

The worker prefers classifier files inside ai. When a classifier is absent, an existing installation can still read its matching apple or banana folder beside the repository. The backend selects the interpreter with FG_AI_PYTHON. See the [launcher guide](../backend/README.md) and [test commands](../docs/testing).

## Datasets and checkpoints

[Training release](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-5g-report) · [Training manifest](assets.json) · [Findings and figures](../docs/scientific)

| Material | Contents |
| --- | --- |
| apple-data | 579 source images and 1,794 processed images. See [split manifest](apple/Resized_224/split_manifest.csv). |
| banana-original | Roboflow export with source attribution and original train, validation and test folders |
| banana-all-images | Flattened copy of the 5,616 banana images |
| banana-split | Project split of the same 5,616 images. See [split metadata](banana/freshguard_split_metadata.csv) and [similarity groups](banana/freshguard_similarity_groups.csv). |
| apple-weights, banana-weights | Each fruit has eight saved classification checkpoints and a YOLO .pt file. The .pt files are separate from the trained .pth checkpoints. |
| [Segmentation](segmentation) | One apple notebook, three banana notebooks and the accompanying notes. Both segmentation checkpoints are now in the simulation release. |

## Training downloads

With Python 3.12 from the repository root, use one of these commands. The helper verifies SHA-256 before extraction. Existing files with different contents are protected. Use a new cache folder if an earlier download was interrupted.

```sh
python ai/download.py --group training --cache ../freshguard-archives
python ai/download.py --group apple-weights
python ai/download.py --group banana-weights
python ai/download.py --group apple-data-224
python ai/download.py --group banana-split
```

The training collection uses about 1.75 GB of downloads plus 1.8 GB of extracted data. Each ZIP is independent. Run notebooks from the corresponding fruit directory after reviewing input paths. The notebooks document historical training and can use additional Colab or training-only dependencies. No notebook is needed to run the worker. For manual installation extract every matching ZIP into ai, including each numbered part. See [file sizes and SHA-256](assets.json). All 15 training plots and confusion matrices are in the results folders above the model weights. No data download is needed for report tables or plots.

## Interpreting the results

| Project classification split | Train | Validation | Test |
| --- | ---: | ---: | ---: |
| Apple, processed | 1,620 | 86 | 88 |
| Banana, regrouped | 3,942 | 844 | 830 |

Count each split once. The processed apple training set includes augmented versions. The three banana folders are alternative layouts of the dataset. For report figures, distinguish per-class metrics, validation and held-out test scores. These results concern classification of individual images. They do not measure detection, tracking, fruit counts or video performance.

- [Apple YOLO classification summary](apple/saved_models/transfer/yolo26n_cls_test_summary.csv) records 88 correct predictions out of 88 test images.
- [Deployed banana MobileNet class metrics](banana/transfer_checkpoints/mobilenet_v3_large_test_class_metrics.csv) are the source for the deployed classifier.
- [Comparison only, banana YOLO classification summary](banana/transfer_checkpoints/yolo26n_cls_test_summary.csv) records 796 correct predictions out of 830 test images.

## Source notes

[Banana Ripeness Classification](https://universe.roboflow.com/roboflow-universe-projects/banana-ripeness-classification), Roboflow Universe Projects, version 2, provided by a Roboflow user under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Project copies were renamed, grouped for similarity and re-split. Source notices are preserved. Apple images and segmentation materials were supplied for this project. Their separate reuse terms should be confirmed with the owners. Upstream model terms apply separately.

Machine-specific paths have been shortened in the publication copies. The CSV files, notebooks and output images may be viewed without loading any model weights.
