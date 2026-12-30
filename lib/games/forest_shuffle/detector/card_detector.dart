import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart';

import 'model_file.dart';
import 'onnx_model.dart';

/// A card half found on a photo. Coordinates are in 0..1 relative to the
/// (rotated) photo; [x] and [y] are the centre of the box.
class Detection {
  final String label;
  final double confidence;
  final double x;
  final double y;
  final double width;
  final double height;

  const Detection({
    required this.label,
    required this.confidence,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });
}

/// Finds Forest Shuffle cards on a photo with an RF-DETR model (Apache-2.0)
/// fine-tuned on the ForestDetector dataset
/// (https://github.com/NINI1988/ForestDetector), see `tool/train_detector/`.
class CardDetector {
  static final ModelFile model = forestShuffleCardModel;
  // Class i of the model is line i (one label per line).
  static const String _labelsAsset =
      'assets/models/forest_shuffle_cards.labels.txt';
  static const int _size = 640;
  // Best balance of wrong and missed cards on the held-out test photos.
  static const double _minConfidence = 0.35;
  static const double _maxOverlap = 0.7;
  // ImageNet normalisation the model was trained with.
  static const _mean = [0.485, 0.456, 0.406];
  static const _std = [0.229, 0.224, 0.225];

  static final CardDetector instance = CardDetector._();

  CardDetector._();

  Future<(OnnxModel, List<String>)>? _loading;

  /// 0..1 while the model is being downloaded (first use on iOS and
  /// Android), otherwise null.
  final ValueNotifier<double?> downloadProgress = ValueNotifier(null);

  /// Downloads (first time only) and loads the model once. Call early to
  /// hide the wait.
  Future<void> warmUp() => _load();

  Future<(OnnxModel, List<String>)> _load() {
    return _loading ??= () async {
      try {
        final labels = (await rootBundle.loadString(_labelsAsset))
            .split('\n')
            .where((l) => l.isNotEmpty)
            .toList();
        final onnx = await OnnxModel.load(model,
            onProgress: (p) => downloadProgress.value = p);
        return (onnx, labels);
      } catch (_) {
        _loading = null; // Allow a retry, e.g. after a network error.
        rethrow;
      } finally {
        downloadProgress.value = null;
      }
    }();
  }

  /// [quarterTurns] rotates the photo clockwise before detection.
  Future<List<Detection>> detect(Uint8List imageBytes,
      {int quarterTurns = 0}) async {
    final (model, labels) = await _load();
    final input = await _prepareInput(imageBytes, quarterTurns % 4);
    final outputs = await model.run('input', input, const [1, 3, _size, _size]);
    return decode(outputs['dets']!, outputs['labels']!, labels);
  }

  /// Stretches the photo to 640x640 (no letterboxing) and returns planar RGB
  /// in 0..1, normalised with the ImageNet mean and deviation.
  static Future<Float32List> _prepareInput(
      Uint8List bytes, int quarterTurns) async {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _size,
      targetHeight: _size,
    );
    final image = (await codec.getNextFrame()).image;
    final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    image.dispose();
    codec.dispose();

    const plane = _size * _size;
    final input = Float32List(3 * plane);
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        // Target pixel (x, y) of the image rotated clockwise.
        final (sx, sy) = switch (quarterTurns) {
          1 => (y, _size - 1 - x),
          2 => (_size - 1 - x, _size - 1 - y),
          3 => (_size - 1 - y, x),
          _ => (x, y),
        };
        final s = (sy * _size + sx) * 4;
        final t = y * _size + x;
        for (var c = 0; c < 3; c++) {
          input[c * plane + t] = (rgba.getUint8(s + c) / 255 - _mean[c]) / _std[c];
        }
      }
    }
    return input;
  }

  /// [boxes] is [1, queries, 4]: box centre and size, relative to the photo.
  /// [logits] is [1, queries, classes]; class i is [labels][i] (the model has
  /// one class more than there are labels, which is never a card).
  static List<Detection> decode(
      Float32List boxes, Float32List logits, List<String> labels) {
    final queries = boxes.length ~/ 4;
    final classes = logits.length ~/ queries;
    final found = <Detection>[];
    for (var q = 0; q < queries; q++) {
      var best = 0;
      var bestLogit = double.negativeInfinity;
      for (var c = 0; c < labels.length; c++) {
        final logit = logits[q * classes + c];
        if (logit > bestLogit) {
          bestLogit = logit;
          best = c;
        }
      }
      final confidence = 1 / (1 + math.exp(-bestLogit));
      if (confidence < _minConfidence) continue;
      found.add(Detection(
        label: labels[best],
        confidence: confidence,
        x: boxes[4 * q],
        y: boxes[4 * q + 1],
        width: boxes[4 * q + 2],
        height: boxes[4 * q + 3],
      ));
    }
    // DETR models rarely put two queries on one card, but when they do the
    // forest would get the card twice.
    return nonMaxSuppression(found);
  }

  /// Keeps the most confident box of every group of boxes that overlap by
  /// more than [_maxOverlap] (any class: two labels can't share one card).
  static List<Detection> nonMaxSuppression(List<Detection> detections) {
    final remaining = [...detections]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <Detection>[];
    while (remaining.isNotEmpty) {
      final best = remaining.removeAt(0);
      kept.add(best);
      remaining.removeWhere((d) => _iou(best, d) >= _maxOverlap);
    }
    return kept;
  }

  static double _iou(Detection a, Detection b) {
    final w = _overlap(a.x, a.width, b.x, b.width);
    final h = _overlap(a.y, a.height, b.y, b.height);
    final inter = w * h;
    if (inter <= 0) return 0;
    return inter / (a.width * a.height + b.width * b.height - inter);
  }

  static double _overlap(double c1, double s1, double c2, double s2) {
    final lo = (c1 - s1 / 2) > (c2 - s2 / 2) ? c1 - s1 / 2 : c2 - s2 / 2;
    final hi = (c1 + s1 / 2) < (c2 + s2 / 2) ? c1 + s1 / 2 : c2 + s2 / 2;
    return hi > lo ? hi - lo : 0;
  }
}
