import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/games/forest_shuffle/detector/card_detector.dart';

Detection box(String label, double confidence, double x) => Detection(
      label: label,
      confidence: confidence,
      x: x,
      y: 0.5,
      width: 0.1,
      height: 0.2,
    );

void main() {
  test('overlapping boxes keep the most confident one, of any class', () {
    final kept = CardDetector.nonMaxSuppression([
      box('Buche', 0.6, 0.5),
      box('Eiche', 0.9, 0.501),
      box('Linde', 0.8, 0.8),
    ]);
    expect(kept.map((d) => d.label), ['Eiche', 'Linde']);
  });

  test('decode keeps confident queries, with class i as label i', () {
    const labels = ['Buche', 'Eiche', 'Linde'];
    // Three queries, four classes (the last one is not a card).
    final boxes = Float32List.fromList([
      0.2, 0.3, 0.1, 0.2, //
      0.7, 0.6, 0.1, 0.2, //
      0.5, 0.5, 0.1, 0.2, //
    ]);
    final logits = Float32List.fromList([
      -5, 2, -5, -5, // Eiche, sigmoid(2) = 0.88
      -5, -5, -1, -5, // Linde at 0.27: below the threshold
      -5, -5, -5, 9, // only the extra class: ignored
    ]);
    final found = CardDetector.decode(boxes, logits, labels);
    expect(found, hasLength(1));
    expect(found.single.label, 'Eiche');
    expect(found.single.confidence, closeTo(0.881, 0.001));
    expect([found.single.x, found.single.y, found.single.width, found.single.height],
        [closeTo(0.2, 1e-6), closeTo(0.3, 1e-6), closeTo(0.1, 1e-6), closeTo(0.2, 1e-6)]);
  });
}
