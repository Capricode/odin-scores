"""Compares ONNX card detectors on a COCO split the way the app runs them:
the photo is stretched to a square, boxes under --conf are dropped, and a
detection is correct when it overlaps a ground-truth card (IoU >= 0.5) and
has its label.

    python eval_onnx.py --split data/roboflow-v16-coco/test \
        --rfdetr runs/small-640/export/rfdetr-small.onnx \
        --yolo forest_shuffle_cards.onnx
"""

import argparse
import json
import time
from pathlib import Path

import numpy as np
import onnxruntime as ort
from PIL import Image, ImageOps

MEAN = np.array([0.485, 0.456, 0.406], np.float32)[:, None, None]
STD = np.array([0.229, 0.224, 0.225], np.float32)[:, None, None]


def load(path: Path, size: int) -> np.ndarray:
    img = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    img = img.resize((size, size), Image.BILINEAR)
    return np.asarray(img, np.float32).transpose(2, 0, 1) / 255


def iou(a, b) -> float:
    """Boxes are (cx, cy, w, h), relative."""
    w = min(a[0] + a[2] / 2, b[0] + b[2] / 2) - max(a[0] - a[2] / 2, b[0] - b[2] / 2)
    h = min(a[1] + a[3] / 2, b[1] + b[3] / 2) - max(a[1] - a[3] / 2, b[1] - b[3] / 2)
    if w <= 0 or h <= 0:
        return 0.0
    return w * h / (a[2] * a[3] + b[2] * b[3] - w * h)


def nms(dets, overlap=0.7):
    dets = sorted(dets, key=lambda d: -d[1])
    kept = []
    for d in dets:
        if all(iou(d[2], k[2]) < overlap for k in kept):
            kept.append(d)
    return kept


class RfDetr:
    def __init__(self, path):
        self.s = ort.InferenceSession(path, providers=["CPUExecutionProvider"])
        self.size = self.s.get_inputs()[0].shape[2]

    def __call__(self, path, conf):
        x = (load(path, self.size) - MEAN) / STD
        boxes, logits = self.s.run(None, {"input": x[None]})
        # The last class is never a card.
        scores = 1 / (1 + np.exp(-logits[0, :, :-1]))
        out = []
        for q in range(scores.shape[0]):
            c = int(scores[q].argmax())
            # Output i is line i of the labels file (COCO category i + 1).
            if scores[q, c] >= conf:
                out.append((c, float(scores[q, c]), boxes[0, q].tolist()))
        return out


class Yolo:
    def __init__(self, path):
        self.s = ort.InferenceSession(path, providers=["CPUExecutionProvider"])

    def __call__(self, path, conf):
        out = self.s.run(None, {"images": load(path, 640)[None]})[0][0]
        boxes, scores = out[:4] / 640, out[4:]
        best = scores.argmax(0)
        dets = [(int(best[i]), float(scores[best[i], i]), boxes[:, i].tolist())
                for i in np.nonzero(scores.max(0) >= conf)[0]]
        return nms(dets)


def evaluate(model, split: Path, conf: float):
    coco = json.loads((split / "_annotations.coco.json").read_text())
    gt = {}
    for a in coco["annotations"]:
        gt.setdefault(a["image_id"], []).append(a)
    tp = fp = fn = 0
    secs = 0.0
    for im in coco["images"]:
        w, h = im["width"], im["height"]
        truth = [(a["category_id"] - 1,
                  [(a["bbox"][0] + a["bbox"][2] / 2) / w, (a["bbox"][1] + a["bbox"][3] / 2) / h,
                   a["bbox"][2] / w, a["bbox"][3] / h]) for a in gt.get(im["id"], [])]
        t = time.perf_counter()
        preds = model(split / im["file_name"], conf)
        secs += time.perf_counter() - t
        used = set()
        for label, _, box in preds:
            match = max(((iou(box, tb), i) for i, (_, tb) in enumerate(truth) if i not in used),
                        default=(0, -1))
            if match[0] >= 0.5 and truth[match[1]][0] == label:
                used.add(match[1])
                tp += 1
            else:
                fp += 1
        fn += len(truth) - len(used)
    n = len(coco["images"])
    return tp, fp, fn, secs / n


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--split", type=Path, required=True)
    p.add_argument("--rfdetr", action="append", default=[])
    p.add_argument("--yolo", action="append", default=[])
    p.add_argument("--conf", type=float, nargs="+", default=[0.5])
    a = p.parse_args()
    models = [(f, RfDetr(f)) for f in a.rfdetr] + [(f, Yolo(f)) for f in a.yolo]
    for name, m in models:
        for conf in a.conf:
            tp, fp, fn, secs = evaluate(m, a.split, conf)
            print(f"{Path(name).name:28s} conf {conf:.2f}  correct {tp:4d}  wrong {fp:3d}  "
                  f"missed {fn:3d}  precision {tp / max(tp + fp, 1):.3f}  "
                  f"recall {tp / max(tp + fn, 1):.3f}  {secs * 1000:.0f} ms/img (CPU)")


if __name__ == "__main__":
    main()
