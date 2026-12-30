import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the licences of code and models that are part of the app but don't
/// come from a package, so they show on the licences page next to the ones
/// Flutter collects from pub packages. The texts are in assets/licenses/;
/// details in lib/games/forest_shuffle/engine/THIRD_PARTY_NOTICES.md.
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    final apache = await rootBundle.loadString('assets/licenses/apache-2.0.txt');
    final mit = await rootBundle.loadString('assets/licenses/forest_detector.txt');
    final v8 = await rootBundle.loadString('assets/licenses/v8.txt');

    yield LicenseEntryWithLineBreaks(
      ['ForestDetector'],
      'Forest Shuffle card catalogue, forest assembly and scoring flow, '
      'translated to Dart, and the card photo dataset the detector was '
      'trained on.\nhttps://github.com/NINI1988/ForestDetector\n\n$mit',
    );
    yield LicenseEntryWithLineBreaks(
      ['forestshuffle'],
      'Copyright 2024 Guido Laures\n\nForest Shuffle card rules, translated '
      'to Dart and changed: UI-only fields were dropped and other forests are '
      'identified by object instead of by player name.\n'
      'https://github.com/glaures/forestshuffle\n\n$apache',
    );
    yield LicenseEntryWithLineBreaks(
      ['RF-DETR'],
      'Copyright 2025 Roboflow, Inc., with parts copyright Baidu, Facebook, '
      'Microsoft, SenseTime, Meta and the HuggingFace team\n\nThe card '
      'detector is RF-DETR Small, fine-tuned on the ForestDetector dataset '
      'and quantized to int8.\nhttps://github.com/roboflow/rf-detr\n\n$apache',
    );
    yield LicenseEntryWithLineBreaks(
      ['V8'],
      'Array.prototype.sort (TimSort), translated to Dart.\n'
      'https://chromium.googlesource.com/v8/v8\n\n$v8',
    );
  });
}
