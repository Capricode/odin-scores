/// A model the app downloads on first use instead of bundling it.
///
/// Models are served from versioned folders that never change (see
/// `deploy/models/README.md`), so a release pins one with its hash and size.
class ModelFile {
  /// Names the version; also used for the file name of the local copy.
  final String version;
  final Uri url;
  final String sha256;
  final int size;

  const ModelFile({
    required this.version,
    required this.url,
    required this.sha256,
    required this.size,
  });

  String get sizeLabel => '${(size / 1e6).round()} MB';
}

/// RF-DETR Small, 640 px, fine-tuned on version 16 of the ForestDetector
/// dataset, int8 (see `tool/train_detector/`).
final forestShuffleCardModel = ModelFile(
  version: 'rfdetr-small-640-v16-int8',
  url: Uri.parse('https://models.apps2.livemotion.ch/forest-shuffle/'
      'rfdetr-small-640-v16-int8/forest_shuffle_cards_rfdetr.onnx'),
  sha256: 'd1f0ad6ceca7d1bded5b8e66682e505c2864fe611807f57b037844bec0773e3f',
  size: 36966024,
);
