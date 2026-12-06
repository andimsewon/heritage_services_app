# Model card: heritage damage detector

## Model and intended use

The public implementation defines `CustomDeta` around Hugging Face `DetaForObjectDetection`, using the `jozhang97/deta-resnet-50` configuration and a ResNet-50 backbone. **DETA is a DETR-family detector.** The configuration is loaded first; the application needs a separate task checkpoint for trained weights.

Intended use: assist inspectors reviewing photographs of traditional Korean wooden heritage structures. The model outputs candidate damage locations and classes for human review.

## Labels and inference

| ID | Class | Korean | Threshold |
| ---: | :--- | :--- | ---: |
| 0 | Splitting | 갈램 | 0.30 |
| 1 | Cracking | 균열 | 0.25 |
| 2 | Decay | 부후 | 0.15 |
| 3 | Crushing / bursting | 압괴·터짐 | 0.25 |

Images are converted to RGB and processed by `DetaImageProcessor`. Candidates are filtered by class-specific thresholds; class-wise NMS uses IoU 0.1. Outputs contain bounding boxes, labels, and confidence scores.

## Training and evaluation record

| Item | Public documentation status |
| :--- | :--- |
| Training dataset source, size, consent/licence | Not documented sufficiently for reproduction |
| Train/validation/test split and leakage control | Not published |
| Training configuration and random seeds | Not published as a reproducible training pipeline |
| F1 = 0.89 in earlier CV/profile | Reported previously; test split, IoU threshold, averaging, and calculation are not documented |
| Per-class benchmark and raw predictions | Not published |
| Inference latency and hardware protocol | Not published |

No verified benchmark claim is made by this model card. The earlier F1 figure should not be used as a headline result until it is tied to a documented test set and evaluation procedure. A fresh evaluation script without the original protocol would not validate that historical number.

## Checkpoint access

The application expects a locally supplied checkpoint, commonly `server/ai/hanok_damage_model.pth`, or a path supplied through `MODEL_PATH`. This model card does not provide a public weight-download endpoint or permission to redistribute lab/partner weights. See [checkpoint loading](./server/ai/README_MODEL.md).

## Limitations

- Robustness to changes in lighting, scale, camera, material, and site has not been established by a published benchmark.
- Confidence scores measure model certainty, not physical damage severity.
- The current service maps the highest confidence to A-D grade labels through a heuristic. This is not a validated structural or conservation assessment.
- A missed detection does not establish that a structure is undamaged.
- Detector outputs require qualified inspection and contextual review.

## Ownership and attribution

This application was developed within the Natural Language Learning Lab's collaborative heritage project. Sewon Kim's stated contribution is application architecture and implementation of the Flutter client, FastAPI backend, and inference integration. This does not imply sole authorship or ownership of the detector, training data, or project IP.

The related software copyright registration is C-2025-044615; the portfolio certificate identifies Jeonbuk National University Industry–Academic Cooperation Foundation as author. Patent status and legal applicants require the filing record; no application number is supplied here.

## Reference implementation

[Model definition](./server/ai/model.py) · [Inference service](./server/ai/service.py) · [Loader](./server/ai/loader.py) · [Project record](https://andimsewon.github.io/heritage-monitoring-project.html)

Documentation review: 6 December 2026.
