# Forest Shuffle card detector training

Fine-tunes [RF-DETR](https://github.com/roboflow/rf-detr) (Apache-2.0, code and
pretrained weights) on NINI1988's Roboflow dataset
[forestshuffle/forestdetector](https://universe.roboflow.com/forestshuffle/forestdetector)
(MIT, used with permission), and exports an ONNX model for the app.

## Data

Export version 16 ("CrossValidatedHD": 88 train / 20 valid / 12 test photos,
full resolution) as COCO into `data/roboflow-v16-coco/`. COCO category `i`
(1..267) is line `i` of `forest_shuffle_cards.labels.txt`. `train.py` checks
this before training.

## Train and export

```sh
uv venv -p 3.12 .venv && uv pip install -p .venv/bin/python -r requirements.txt
cp ../../assets/models/forest_shuffle_cards.labels.txt .
.venv/bin/python train.py --dataset data/roboflow-v16-coco --output runs/small-640
.venv/bin/python eval_onnx.py --split data/roboflow-v16-coco/test \
    --rfdetr runs/small-640/export/rfdetr-small.onnx --conf 0.3 0.5 0.7
```

RF-DETR Small at 640 px takes about 8 minutes for 100 epochs on an RTX 4000
Ada (about 7 GB VRAM).

Then quantize it and upload it to the models server (the app downloads it
from there, see `deploy/models/README.md`):

```sh
.venv/bin/python shrink.py runs/small-640/export/rfdetr-small.onnx
../../deploy/models/upload.sh rfdetr-small-640-v17-int8 \
    runs/small-640/export/rfdetr-small.int8.onnx forest_shuffle_cards.labels.txt
```

Results of the shipped model (version 16, RF-DETR Small, 640 px, int8) on the
12 test photos (557 cards), with the app's threshold of 0.35: 520 correct,
23 wrong, 37 missed (precision 0.958, recall 0.934). ONNX Runtime Web 1.30
(wasm) gives the same results within one card. The int8 model is as accurate
as the fp32 one at a third of the size. The test photos are new to this model,
but ForestDetector's YOLO model was trained on them, so they can't compare the
two.

## The exported model

- Input `input`, `[1, 3, 640, 640]`: the photo stretched to 640x640, RGB in
  0..1, then normalised with the ImageNet mean `(0.485, 0.456, 0.406)` and
  std `(0.229, 0.224, 0.225)`.
- Output `dets`, `[1, 300, 4]`: box centre x/y and width/height, relative (0..1).
- Output `labels`, `[1, 300, 268]`: logits; apply a sigmoid. Index `i` is
  line `i` of the labels file (the last index is never a card). No NMS is
  needed.
