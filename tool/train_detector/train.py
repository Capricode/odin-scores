"""Fine-tunes RF-DETR (Apache-2.0) on the Forest Shuffle card dataset and
exports it to ONNX.

The dataset is NINI1988's Roboflow project forestshuffle/forestdetector (MIT),
exported as COCO: <dataset>/{train,valid,test}/_annotations.coco.json. COCO
category i (1..267) is line i of assets/models/forest_shuffle_cards.labels.txt;
category 0 ("cards") is Roboflow's unused parent class.

    python train.py --dataset data/roboflow-v16-coco --output runs/small-640
"""

import argparse
import json
from pathlib import Path

from rfdetr import RFDETRMedium, RFDETRNano, RFDETRSmall

MODELS = {"nano": RFDETRNano, "small": RFDETRSmall, "medium": RFDETRMedium}


def check_labels(dataset: Path, labels: Path) -> int:
    cats = json.loads((dataset / "train" / "_annotations.coco.json").read_text())
    names = [c["name"] for c in sorted(cats["categories"], key=lambda c: c["id"])]
    expected = labels.read_text().split("\n")
    if names[1:] != [l for l in expected if l]:
        raise SystemExit(f"classes of {dataset} differ from {labels}")
    return len(names) - 1


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--dataset", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--labels", type=Path,
                   default=Path(__file__).parent / "forest_shuffle_cards.labels.txt")
    p.add_argument("--model", choices=MODELS, default="small")
    # A multiple of 64. The app stretches the photo to a square of this size.
    p.add_argument("--resolution", type=int, default=640)
    p.add_argument("--epochs", type=int, default=100)
    p.add_argument("--batch-size", type=int, default=4)
    p.add_argument("--grad-accum", type=int, default=4)
    p.add_argument("--lr", type=float, default=1e-4)
    p.add_argument("--workers", type=int, default=8)
    p.add_argument("--export-only", action="store_true",
                   help="skip training, export <output>/checkpoint_best_total.pth")
    a = p.parse_args()

    num_classes = check_labels(a.dataset, a.labels)
    a.output.mkdir(parents=True, exist_ok=True)

    if not a.export_only:
        model = MODELS[a.model](resolution=a.resolution)
        model.train(
            dataset_dir=str(a.dataset),
            output_dir=str(a.output),
            epochs=a.epochs,
            batch_size=a.batch_size,
            grad_accum_steps=a.grad_accum,
            lr=a.lr,
            num_workers=a.workers,
            run_test=True,
            seed=42,
        )

    best = a.output / "checkpoint_best_total.pth"
    model = MODELS[a.model](resolution=a.resolution, num_classes=num_classes,
                            pretrain_weights=str(best))
    onnx = model.export(output_dir=str(a.output / "export"), verbose=False)
    print(f"exported {onnx}")


if __name__ == "__main__":
    main()
