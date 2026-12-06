<p><img src="./assets/portfolio-banner.svg" width="100%" alt="Heritage Damage Inspection" /></p>

# Heritage Damage Inspection

**Applied computer vision · Cross-platform field-survey system**

A Flutter application and FastAPI backend for heritage records, image-based damage detection, and collaborative survey management. The system connects a public heritage API, a PyTorch inference service, and Firebase-backed survey records.

[Model card](./MODEL_CARD.md) · [Case study & contribution](https://andimsewon.github.io/heritage-monitoring-project.html) · [한국어 문서](./README_kor.md) · [Setup guide](./QUICKSTART.md) · [Deployment](./DOCKER_DEPLOYMENT.md)

<img src="https://raw.githubusercontent.com/andimsewon/andimsewon.github.io/main/assets/heritage-monitoring-project/main.jpeg" width="760" alt="Heritage inspection project overview" />

## What is implemented

| Capability | Implementation |
| :--- | :--- |
| Heritage discovery | Search and detail views backed by a heritage API proxy |
| Field surveys | Photographs, structured records, inspector notes, edit history |
| AI inference | DETA-based object detection, class thresholds, class-wise NMS |
| Client | Flutter/Dart, with web and mobile targets |
| Data | Firebase Firestore and Storage |
| API | FastAPI routes and interactive API documentation |

**My contribution:** system architecture and implementation of the Flutter client, FastAPI backend, and PyTorch inference integration within NLL Lab's collaborative heritage project. See the linked case study for the project record and attribution.

## Architecture

```mermaid
flowchart TD
    I["Inspector / field photograph"] --> F["Flutter survey application"]
    F --> A["FastAPI"]
    A --> H["Heritage API proxy"]
    A --> M["DETA inference service"]
    M --> B["Boxes, labels, confidence"]
    B --> F
    F --> S["Firestore records / Storage images"]
    S --> F
```

The detection service returns image-space bounding boxes and class scores. Survey records retain inspector input alongside model output.

## Detection model

The public implementation uses `DetaForObjectDetection` configured with `jozhang97/deta-resnet-50`; the application loads a local task checkpoint. It should not be described as a CLIP implementation.

| ID | Damage class | Confidence threshold |
| ---: | :--- | ---: |
| 0 | Splitting / 갈램 | 0.30 |
| 1 | Cracking / 균열 | 0.25 |
| 2 | Decay / 부후 | 0.15 |
| 3 | Crushing or burst damage / 압괴·터짐 | 0.25 |

Class-wise NMS uses IoU **0.1**. See [model.py](./server/ai/model.py), [service.py](./server/ai/service.py), and the [checkpoint guide](./server/ai/README_MODEL.md).

**Interpretation:** the current A–D grading heuristic is derived from the highest detection confidence. Confidence is not physical damage severity; the heuristic is not a validated severity assessment and requires inspector review.

## Local setup

Prerequisites: Flutter/Dart compatible with the project, Python 3.10+, a configured Firebase project, and the task checkpoint for AI inference. Model weights and Firebase configuration must be supplied locally.

```bash
git clone https://github.com/andimsewon/heritage_services_app.git
cd heritage_services_app
python -m venv .venv
source .venv/bin/activate
python -m pip install -r server/requirements.txt
```

Place the checkpoint at `server/ai/hanok_damage_model.pth`, or point `MODEL_PATH` to an absolute checkpoint path. From the repository root:

```bash
cd server
python -m uvicorn main:app --host 127.0.0.1 --port 8080 --reload
```

In a second terminal, from the repository root:

```bash
cd my_cross_app
flutter pub get
flutter run -d chrome \
  --dart-define=API_BASE=http://localhost:8080 \
  --dart-define=AI_BASE=http://localhost:8080
```

Provide the Firebase values required by your local build. Platform configuration files belong in your local environment. See the existing setup guides for the full integration steps.

## Inspect the API

With the backend running, open `http://localhost:8080/docs`.

| Route | Purpose |
| :--- | :--- |
| `GET /health` | Service health |
| `GET /heritage/list` | Heritage search |
| `GET /heritage/detail` | Heritage detail |
| `GET /ai/model/status` | Checkpoint loading status |
| `POST /ai/damage/infer` | Multipart image inference |

## Evidence & evaluation

The public repository demonstrates application and inference integration. The [case study](https://andimsewon.github.io/heritage-monitoring-project.html) links a registered software copyright record (C-2025-044615) attributed to Jeonbuk National University Industry–Academic Cooperation Foundation.

An F1 value appears in earlier personal materials, but a labelled evaluation split and metric calculation are not published here. This README therefore does not present it as a reproducible benchmark or deployment guarantee.

A useful next evaluation would publish per-class precision/recall, false-negative examples, latency under stated hardware, and threshold calibration on held-out inspection photographs.

## Documentation

- [PROJECT_STRUCTURE.md](./PROJECT_STRUCTURE.md): application layout
- [server/README.md](./server/README.md): backend reference
- [server/ai/README_MODEL.md](./server/ai/README_MODEL.md): checkpoint format and loading
- [DOCKER_DEPLOYMENT.md](./DOCKER_DEPLOYMENT.md): Docker deployment
- [README_HANDOVER_KO.md](./README_HANDOVER_KO.md): Korean handover

## Reuse

The project's existing terms describe internal use. Public source visibility does not itself grant an open-source licence to the software, weights, images, or institutional materials.
