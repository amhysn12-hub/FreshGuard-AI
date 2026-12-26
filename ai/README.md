# AI materials for the project report

Download the [release assets](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/freshguard-5g-report) and merge the extracted apple and banana folders here. Run notebooks with the corresponding fruit directory as the working directory. Review paths, datasets and runtime dependencies before running any cells. Some segmentation notebooks use Colab and refer to external files. The saved outputs document earlier runs. This publication did not retrain or re-evaluate models.

| Material | Contents |
| --- | --- |
| apple-data | 579 source images and 1,794 processed images. See [split manifest](apple/Resized_224/split_manifest.csv). |
| banana-original | Roboflow export with source attribution and original train, validation and test folders |
| banana-all-images | Flattened copy of the 5,616 banana images |
| banana-split | Project split of the same 5,616 images. See [split metadata](banana/freshguard_split_metadata.csv) and [similarity groups](banana/freshguard_similarity_groups.csv). |
| apple-weights, banana-weights | Each fruit has eight saved classification checkpoints and a YOLO .pt file. The .pt files are separate from the trained .pth checkpoints. |
| [Segmentation](segmentation) | One apple notebook, three banana notebooks and the accompanying notes. No separate segmentation weights were supplied. |

## Download options

With Python 3.12 from the repository root, use one of these commands. The helper verifies SHA-256 before extraction. Existing files with different contents are protected. Use a new cache folder if an earlier download was interrupted.

```sh
python ai/download.py --cache ../freshguard-archives
python ai/download.py --group apple-weights
python ai/download.py --group banana-weights
python ai/download.py --group apple-data-224
python ai/download.py --group banana-split
```

The full set uses about 1.75 GB of downloads plus 1.8 GB of extracted data. Each ZIP is independent. For manual installation extract every matching ZIP into ai, including each numbered part. See [file sizes and SHA-256](assets.json). All 15 training plots and confusion matrices are in the results folders above the model weights. No data download is needed for report tables or plots.

## Interpreting the results

| Project classification split | Train | Validation | Test |
| --- | ---: | ---: | ---: |
| Apple, processed | 1,620 | 86 | 88 |
| Banana, regrouped | 3,942 | 844 | 830 |

Count each split once. The processed apple training set includes augmented versions. The three banana folders are alternative layouts of the dataset. For report figures, distinguish per-class metrics, validation and held-out test scores. These results concern classification of individual images. They do not measure detection, tracking, fruit counts or video performance.

- [Apple YOLO classification summary](apple/saved_models/transfer/yolo26n_cls_test_summary.csv) records 88 correct predictions out of 88 test images.
- [Banana YOLO classification summary](banana/transfer_checkpoints/yolo26n_cls_test_summary.csv) records 796 correct predictions out of 830 test images.

## Source notes

[Banana Ripeness Classification](https://universe.roboflow.com/roboflow-universe-projects/banana-ripeness-classification), Roboflow Universe Projects, version 2, provided by a Roboflow user under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Project copies were renamed, grouped for similarity and re-split. Source notices are preserved. Apple images and segmentation materials were supplied for this project. Their separate reuse terms should be confirmed with the owners. Upstream model terms apply separately.

Machine-specific paths have been shortened in the publication copies. The CSV files, notebooks and output images may be viewed without loading any model weights.
