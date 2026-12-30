import 'dart:io';

import 'package:crypto/crypto.dart';

import 'model_file.dart';

class ModelDownloadException implements Exception {
  final String message;

  const ModelDownloadException(this.message);

  @override
  String toString() => message;
}

/// Returns the local copy of [model] in [dir], downloading it first if
/// needed. [onProgress] gets 0..1 while downloading.
///
/// The download goes to a `.part` file and only becomes the model once its
/// size and SHA-256 match, so an interrupted or wrong download is never used.
/// Other files in [dir] (older models) are deleted afterwards.
Future<File> ensureModel(
  ModelFile model,
  Directory dir, {
  void Function(double progress)? onProgress,
  HttpClient? client,
}) async {
  final file = File('${dir.path}/${model.version}.onnx');
  // The hash was checked before the file got its name.
  if (await file.exists() && await file.length() == model.size) return file;

  await dir.create(recursive: true);
  final part = File('${file.path}.part');
  final http = client ?? HttpClient();
  try {
    final response = await (await http.getUrl(model.url)).close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw ModelDownloadException(
          'Download failed (HTTP ${response.statusCode}).');
    }
    final digest = _DigestSink();
    final hasher = sha256.startChunkedConversion(digest);
    final out = part.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        out.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        if (received > model.size) {
          throw const ModelDownloadException(
              'The downloaded model is larger than expected.');
        }
        onProgress?.call(received / model.size);
      }
    } finally {
      await out.close();
    }
    hasher.close();
    if (received != model.size || digest.value.toString() != model.sha256) {
      throw const ModelDownloadException(
          'The downloaded model is damaged. Please try again.');
    }
    await part.rename(file.path);
  } catch (_) {
    if (await part.exists()) await part.delete();
    rethrow;
  } finally {
    if (client == null) http.close();
  }

  await for (final entry in dir.list()) {
    if (entry is File && entry.path != file.path) {
      try {
        await entry.delete();
      } on FileSystemException {
        // Not worth failing over; it is retried with the next model.
      }
    }
  }
  return file;
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
