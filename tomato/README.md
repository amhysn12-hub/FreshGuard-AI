# Fresh Guard AI · Tomato maturity experiments

دراسة تجريبية لتصنيف البندورة إلى ست مراحل نضج. روابط البيانات والدفاتر والتقارير أدناه. بقيت التجربة خارج التطبيق بسبب الحاجة إلى مراجعة مستقلة للتصنيفات وضيق الوقت المتاح لاختبار الشحنات.

This offline study investigated mature green, breaker, turning, pink, light red and red tomatoes. The application monitors bananas and apples. Tomato grading still needs independent annotation review and shipment trials.

[Illustrated report](reports/Tomato_Illustrated.docx) · [Report from the archive](reports/Tomato_Archive.docx) · [All twelve test runs](results/test_comparison.csv)

## Download the images

| ZIP archive | Images | Source |
| --- | ---: | --- |
| [Classification_6_Stages.zip](https://github.com/amhysn12-hub/FreshGuard-AI/releases/download/tomato-data-v1/Classification_6_Stages.zip) | 1,626 | Roboflow Universe • 6 Stages of Tomato Maturity |
| [Classification_IEEE.zip](https://github.com/amhysn12-hub/FreshGuard-AI/releases/download/tomato-data-v1/Classification_IEEE.zip) | 1,625 | Roboflow Universe • Tomato Maturity Detection – IEEE |
| [FreshGuard_Classified.zip](https://github.com/amhysn12-hub/FreshGuard-AI/releases/download/tomato-data-v1/FreshGuard_Classified.zip) | 2,629 | Kaggle • six folders labelled by the team |

[Data release](https://github.com/amhysn12-hub/FreshGuard-AI/releases/tag/tomato-data-v1) · [SHA-256 checksums](data/SHA256SUMS)

Keep the downloads separate. The first two archives share 1,625 byte-identical images. Combining them would duplicate observations. These are the supplied image folders. They do not contain the original YOLO label files or saved model weights. The team provided permission to publish the images. No separate license files or verified Kaggle version URL accompanied them.

## Notebooks and saved outputs

| Notebook | Figures in cell order |
| --- | --- |
| [01 · annotation audit](notebooks/01_annotation_audit.ipynb) | [View 5 figures](results/figures/01_annotation_audit) |
| [02 · ieee cnn](notebooks/02_ieee_cnn.ipynb) | [View 4 figures](results/figures/02_ieee_cnn) |
| [03 · ieee augmentation](notebooks/03_ieee_augmentation.ipynb) | [View 1 figures](results/figures/03_ieee_augmentation) |
| [04 · ieee augmented cnn](notebooks/04_ieee_augmented_cnn.ipynb) | [View 5 figures](results/figures/04_ieee_augmented_cnn) |
| [05 · ieee sweep](notebooks/05_ieee_sweep.ipynb) | [View 12 figures](results/figures/05_ieee_sweep) |
| [06 · ieee transfer](notebooks/06_ieee_transfer.ipynb) | [View 6 figures](results/figures/06_ieee_transfer) |
| [07 · baseline](notebooks/07_baseline.ipynb) | [View 6 figures](results/figures/07_baseline) |
| [08 · weighted augmented](notebooks/08_weighted_augmented.ipynb) | [View 6 figures](results/figures/08_weighted_augmented) |
| [09 · weighted only](notebooks/09_weighted_only.ipynb) | [View 6 figures](results/figures/09_weighted_only) |

The notebooks preserve recorded runs. Local Windows usernames were replaced by YOUR_USER and interactive outputs were simplified. Inspect data paths and training cells before running. The original annotation audit requires external annotation files. For notebooks 07–09, point DATASET_ZIP at FreshGuard_Classified.zip. Generated augmentation sets and checkpoints are not bundled.

## Results and interpretation

* **IEEE validation.** The [augmentation sweep](results/ieee_augmentation.csv) reached 73.10% accuracy at a minimum target of 600 per class. [ResNet50](results/ieee_transfer.csv) reached 86.86% on 487 validation images. [Annotation matches](results/annotation_matches.csv) measure box correspondence, not grading quality.
* **Manual grading.** The team used [USDA surface colour stages](https://www.law.cornell.edu/cfr/text/7/51.1860) to group 2,629 images. The [split](results/stage_counts.csv) comprised 1,840 training, 394 validation and 395 test images. [Class weights](results/class_weights.csv) use training counts only.
* **Kaggle test.** Notebook 07 used uniform weights. Notebook 08 combined weighting and augmentation except for YOLO, which used augmentation alone. Notebook 09 used weighting alone. The comparison records proportions between zero and one. The highest accuracy was 94.18% (372/395) from the baseline CNN. The [individual pass](results/cnn_individual_test.csv) recorded 94.43% (373/395) with only 10/15 breaker images correct. The saved outputs do not establish the reason for the difference. The individual and comparison ResNet50 scores also differ (91.39% and 91.14%).

![Baseline CNN test confusion matrix](results/figures/07_baseline/cell_24_02.png)
