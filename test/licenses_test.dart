import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/utils/licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the licences of code and models outside packages are registered', () async {
    registerLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final byPackage = {for (final e in entries) ...{for (final p in e.packages) p: e}};
    for (final p in ['ForestDetector', 'forestshuffle', 'RF-DETR', 'V8']) {
      expect(byPackage, contains(p));
    }
    String text(String p) => byPackage[p]!.paragraphs.map((x) => x.text).join('\n');
    expect(text('ForestDetector'), contains('Copyright (c) 2025 NINI1988'));
    expect(text('forestshuffle'), contains('Guido Laures'));
    expect(text('RF-DETR'), contains('END OF TERMS AND CONDITIONS'));
    expect(text('V8'), contains('the V8 project authors'));
  });
}
