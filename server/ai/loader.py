"""
AI model loader and runtime state helpers.
"""

from __future__ import annotations

import glob
import os
import sys
import time
import traceback
import zipfile
from pathlib import Path

import torch
from transformers import DetaImageProcessor

from .model import CustomDeta

AI_DIR = Path(__file__).resolve().parent
DEFAULT_NUM_CLASSES = 4
KOREAN_LABELS = {0: "박락", 1: "균열", 2: "부식", 3: "오염/변색"}
DETA_MODEL_NAME = "jozhang97/deta-resnet-50"

PREFERRED_MODEL_HINTS = [
    "hanok_damage_model.pth",
    "hanok_damage_model.pt",
    "best_model.pth",
    "best_model.pt",
    "models/hanok_damage_model.pth",
    "models/hanok_damage_model.pt",
    "models/best_model.pth",
    "models/best_model.pt",
    "hanok_damage_model_1108/best_model.pth",
    "hanok_damage_model_1108/best_model.pt",
]

model = None
processor = None
id2label = None
id2label_korean = None
resolved_model_path = None


def _setup_numpy_compatibility() -> None:
    try:
        import numpy.core as numpy_core

        if "numpy._core" not in sys.modules:
            sys.modules["numpy._core"] = numpy_core
            sys.modules["numpy._core._multiarray_umath"] = numpy_core._multiarray_umath
    except Exception:
        pass


def _resolve_path_hint(path_hint: str | None) -> str | None:
    if not path_hint:
        return None

    candidate = Path(path_hint)
    if not candidate.is_absolute():
        candidate = AI_DIR / candidate

    if candidate.is_dir():
        return _find_best_checkpoint(candidate)
    if candidate.is_file():
        return str(candidate)
    return None


def _find_model_path() -> str | None:
    env_path = os.getenv("MODEL_PATH")
    if env_path:
        resolved = _resolve_path_hint(env_path)
        if resolved:
            return resolved
        print(f"[AI] MODEL_PATH does not exist: {env_path}")

    for hint in PREFERRED_MODEL_HINTS:
        resolved = _resolve_path_hint(hint)
        if resolved:
            return resolved

    pt_files = glob.glob(str(AI_DIR / "*.pt"))
    pth_files = glob.glob(str(AI_DIR / "*.pth"))
    all_files = pt_files + pth_files
    if all_files:
        return max(all_files, key=os.path.getmtime)

    return None


def _find_best_checkpoint(model_dir: Path) -> str | None:
    checkpoint_files = sorted(model_dir.glob("*.pth")) + sorted(model_dir.glob("*.pt"))
    if not checkpoint_files:
        print(f"[AI] No checkpoint files found in {model_dir}")
        return None

    print(f"[AI] Found {len(checkpoint_files)} checkpoint files in {model_dir}")

    best_checkpoint_path = None
    best_map_value = float("-inf")

    for ckpt_path in checkpoint_files:
        try:
            checkpoint = torch.load(str(ckpt_path), map_location="cpu", weights_only=False)
            best_map = checkpoint.get("best_map", float("-inf"))
            epoch = checkpoint.get("epoch", -1)
            epoch_text = epoch + 1 if isinstance(epoch, int) and epoch >= 0 else "N/A"
            map_text = f"{best_map:.4f}" if isinstance(best_map, (int, float)) else "N/A"
            print(f"[AI]   {ckpt_path.name} - Epoch: {epoch_text}, Best mAP: {map_text}")

            if isinstance(best_map, (int, float)) and best_map > best_map_value:
                best_map_value = float(best_map)
                best_checkpoint_path = str(ckpt_path)
        except Exception as exc:
            print(f"[AI]   Failed to inspect {ckpt_path.name}: {exc}")

    if best_checkpoint_path:
        print(
            f"[AI] Using best checkpoint {Path(best_checkpoint_path).name} "
            f"(best_map={best_map_value:.4f})"
        )
        return best_checkpoint_path

    fallback = max(checkpoint_files, key=lambda path: path.stat().st_mtime)
    print(f"[AI] Falling back to most recent checkpoint: {fallback.name}")
    return str(fallback)


def _validate_model_file(model_path: str) -> bool:
    if not os.path.exists(model_path):
        print(f"[AI] Model file does not exist: {model_path}")
        return False

    file_size_mb = os.path.getsize(model_path) / (1024 * 1024)
    print(f"[AI] Model file size: {file_size_mb:.2f} MB")

    if model_path.endswith((".pth", ".pt")):
        try:
            with zipfile.ZipFile(model_path, "r") as archive:
                archive.testzip()
            print("[AI] Zip integrity check passed.")
        except zipfile.BadZipFile:
            print("[AI] Checkpoint is not a zip archive. Continuing.")
        except Exception as exc:
            print(f"[AI] Integrity check skipped after error: {str(exc)[:100]}")

    return True


def _load_checkpoint(model_path: str):
    methods = [
        ("torch.load(weights_only=False)", lambda: torch.load(model_path, map_location="cpu", weights_only=False)),
        ("torch.load(weights_only=True)", lambda: torch.load(model_path, map_location="cpu", weights_only=True)),
    ]

    last_error = None
    for name, loader in methods:
        try:
            print(f"[AI] Trying checkpoint load via {name}")
            checkpoint = loader()
            print(f"[AI] Loaded checkpoint via {name}")
            return checkpoint
        except Exception as exc:
            last_error = exc
            print(f"[AI] {name} failed: {str(exc)[:200]}")

    if last_error:
        raise last_error
    raise RuntimeError("Checkpoint load failed for an unknown reason.")


def _extract_labels(checkpoint):
    labels = checkpoint.get("id2label")
    if isinstance(labels, dict) and labels:
        num_classes = len(labels)
        english_labels = labels
    else:
        num_classes = int(checkpoint.get("num_classes", DEFAULT_NUM_CLASSES))
        english_labels = {i: f"LABEL_{i}" for i in range(num_classes)}

    korean_labels = {index: value for index, value in KOREAN_LABELS.items() if index < num_classes}
    return num_classes, english_labels, korean_labels


def _load_model_state(model_instance: CustomDeta, checkpoint) -> None:
    if "model_state_dict" in checkpoint:
        state_dict = checkpoint["model_state_dict"]
    else:
        state_dict = checkpoint

    for key, value in list(state_dict.items()):
        if isinstance(value, torch.Tensor):
            state_dict[key] = value.to(torch.float32)

    model_instance.model.load_state_dict(state_dict, strict=False)


def _select_device() -> torch.device:
    if torch.cuda.is_available():
        try:
            torch.cuda.empty_cache()
            device = torch.device("cuda")
            print(f"[AI] Using CUDA device: {torch.cuda.get_device_name(0)}")
            return device
        except Exception as exc:
            print(f"[AI] CUDA unavailable, falling back to CPU: {exc}")

    print("[AI] Using CPU device.")
    return torch.device("cpu")


def _load_processor():
    for attempt in range(3):
        try:
            return DetaImageProcessor.from_pretrained(DETA_MODEL_NAME)
        except Exception as exc:
            if attempt == 2:
                raise
            print(f"[AI] Processor load retry {attempt + 1}/2 after error: {exc}")
            time.sleep(1)


def load_ai_model(max_retries=3, retry_delay=2):
    global model, processor, id2label, id2label_korean, resolved_model_path

    for attempt in range(max_retries):
        try:
            if attempt > 0:
                delay = retry_delay * attempt
                print(f"[AI] Retry {attempt}/{max_retries - 1} in {delay}s")
                time.sleep(delay)

            model_path = _find_model_path()
            if not model_path:
                if attempt == max_retries - 1:
                    print("[AI] No model file found.")
                    return False
                continue

            resolved_model_path = model_path
            print(f"[AI] Loading model from: {model_path}")

            if not _validate_model_file(model_path):
                if attempt == max_retries - 1:
                    resolved_model_path = None
                    return False
                continue

            _setup_numpy_compatibility()
            checkpoint = _load_checkpoint(model_path)
            num_classes, id2label, id2label_korean = _extract_labels(checkpoint)
            device = _select_device()

            try:
                loaded_model = CustomDeta(num_labels=num_classes)
                _load_model_state(loaded_model, checkpoint)
                loaded_model = loaded_model.to(device)
                loaded_model.eval()
            except RuntimeError as exc:
                if "out of memory" in str(exc).lower() or "cuda" in str(exc).lower():
                    print("[AI] GPU load failed, retrying on CPU.")
                    device = torch.device("cpu")
                    loaded_model = CustomDeta(num_labels=num_classes)
                    _load_model_state(loaded_model, checkpoint)
                    loaded_model = loaded_model.to(device)
                    loaded_model.eval()
                else:
                    raise

            loaded_processor = _load_processor()

            model = loaded_model
            processor = loaded_processor

            print("[AI] Model load complete.")
            print(f"[AI]    classes: {num_classes}")
            print(f"[AI]    labels: {id2label}")
            print(f"[AI]    labels_korean: {id2label_korean}")
            print(f"[AI]    device: {device}")
            return True

        except Exception as exc:
            print(f"[AI] Model load failed ({attempt + 1}/{max_retries}): {exc}")
            if attempt == max_retries - 1:
                traceback.print_exc()
                model = None
                processor = None
                id2label = None
                id2label_korean = None
                resolved_model_path = None
                return False

            model = None
            processor = None
            id2label = None
            id2label_korean = None

    return False


def get_model():
    return model


def get_processor():
    return processor


def get_id2label():
    return id2label


def get_id2label_korean():
    return id2label_korean


def is_model_loaded():
    return model is not None and processor is not None


def get_resolved_model_path():
    return resolved_model_path


def resolve_model_path():
    return _find_model_path()
