import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odin_score_keeper/games/forest_shuffle/detector/model_download.dart';
import 'package:odin_score_keeper/games/forest_shuffle/detector/model_file.dart';

void main() {
  late HttpServer server;
  late Directory dir;
  late List<int> body;
  var requests = 0;
  var status = HttpStatus.ok;

  setUp(() async {
    body = utf8.encode('not really an onnx model ' * 1000);
    requests = 0;
    status = HttpStatus.ok;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests++;
      request.response.statusCode = status;
      if (status == HttpStatus.ok) request.response.add(body);
      request.response.close();
    });
    dir = await Directory.systemTemp.createTemp('models');
  });

  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  ModelFile model({String? hash, int? size, String version = 'v1'}) => ModelFile(
        version: version,
        url: Uri.parse('http://${server.address.host}:${server.port}/$version/model.onnx'),
        sha256: hash ?? sha256.convert(body).toString(),
        size: size ?? body.length,
      );

  List<String> files() => [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();

  test('downloads once, reports progress and reuses the copy', () async {
    final progress = <double>[];
    final file = await ensureModel(model(), dir, onProgress: progress.add);
    expect(await file.readAsBytes(), body);
    expect(progress.last, 1.0);
    expect(files(), ['v1.onnx']);

    await ensureModel(model(), dir);
    expect(requests, 1);
  });

  test('a damaged download is deleted and not used', () async {
    await expectLater(ensureModel(model(hash: 'ff' * 32), dir),
        throwsA(isA<ModelDownloadException>()));
    expect(files(), isEmpty);
  });

  test('a download larger than expected is stopped', () async {
    await expectLater(ensureModel(model(size: 100), dir),
        throwsA(isA<ModelDownloadException>()));
    expect(files(), isEmpty);
  });

  test('an HTTP error fails without leaving files', () async {
    status = HttpStatus.notFound;
    await expectLater(ensureModel(model(), dir), throwsA(isA<ModelDownloadException>()));
    expect(files(), isEmpty);
  });

  test('a new model version replaces the old copy', () async {
    await ensureModel(model(version: 'v1'), dir);
    await ensureModel(model(version: 'v2'), dir);
    expect(files(), ['v2.onnx']);
  });
}
