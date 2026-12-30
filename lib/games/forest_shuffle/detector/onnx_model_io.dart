import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

import 'model_download.dart';
import 'model_file.dart';

class OnnxModel {
  final OrtSession _session;

  OnnxModel._(this._session);

  /// Downloads [model] on first use and opens it. The copy is kept in the
  /// cache folder: it isn't backed up, and if the system clears it the model
  /// is downloaded again.
  static Future<OnnxModel> load(ModelFile model,
      {void Function(double progress)? onProgress}) async {
    final dir = Directory('${(await getApplicationCacheDirectory()).path}/models');
    final file = await ensureModel(model, dir, onProgress: onProgress);
    return OnnxModel._(await OnnxRuntime().createSession(file.path));
  }

  /// Runs the model with one float32 input and returns its outputs by name.
  Future<Map<String, Float32List>> run(
      String inputName, Float32List input, List<int> shape) async {
    final tensor = await OrtValue.fromList(input, shape);
    try {
      final outputs = await _session.run({inputName: tensor});
      try {
        return {
          for (final MapEntry(:key, :value) in outputs.entries)
            key: switch (await value.asFlattenedList()) {
              final Float32List data => data,
              final data => Float32List.fromList(data.cast<double>()),
            },
        };
      } finally {
        for (final o in outputs.values) {
          await o.dispose();
        }
      }
    } finally {
      await tensor.dispose();
    }
  }
}
