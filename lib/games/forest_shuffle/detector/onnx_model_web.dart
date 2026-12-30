import 'dart:js_interop';
import 'dart:typed_data';

import 'model_file.dart';

// The flutter_onnxruntime web plugin copies tensors element by element
// through Dart lists (millions of boxed numbers for this model), which gets
// the tab killed on iPhones. These bindings hand typed arrays to ONNX Runtime
// Web (loaded in web/index.html) without copying.

@JS('ort.InferenceSession.create')
external JSPromise<_InferenceSession> _createSession(JSString url, JSAny options);

extension type _InferenceSession._(JSObject _) implements JSObject {
  external JSPromise<JSObject> run(JSObject feeds);
  external JSArray<JSString> get outputNames;
}

@JS('ort.Tensor')
extension type _Tensor._(JSObject _) implements JSObject {
  external factory _Tensor(JSString type, JSFloat32Array data, JSArray<JSNumber> dims);
  external JSFloat32Array get data;
  external void dispose();
}

extension on JSObject {
  external JSAny? operator [](JSString key);
  external void operator []=(JSString key, JSAny? value);
}

class OnnxModel {
  final _InferenceSession _session;

  OnnxModel._(this._session);

  /// ONNX Runtime Web fetches [model] itself; the models server allows it
  /// (CORS) and lets the browser cache it for a year. [onProgress] isn't
  /// called on the web.
  static Future<OnnxModel> load(ModelFile model,
      {void Function(double progress)? onProgress}) async {
    final options = {
      'executionProviders': ['wasm'],
      // Lower peak memory; iOS kills tabs that use too much.
      'enableCpuMemArena': false,
      'enableMemPattern': false,
    }.jsify()!;
    return OnnxModel._(await _createSession(model.url.toString().toJS, options).toDart);
  }

  /// Runs the model with one float32 input and returns its outputs by name.
  Future<Map<String, Float32List>> run(
      String inputName, Float32List input, List<int> shape) async {
    final tensor = _Tensor('float32'.toJS, input.toJS, [for (final d in shape) d.toJS].toJS);
    final feeds = JSObject()..[inputName.toJS] = tensor;
    try {
      final outputs = await _session.run(feeds).toDart;
      final result = <String, Float32List>{};
      for (final name in _session.outputNames.toDart) {
        final output = outputs[name]! as _Tensor;
        // Copy out of the tensor so it can be released right away.
        result[name.toDart] = Float32List.fromList(output.data.toDart);
        output.dispose();
      }
      return result;
    } finally {
      tensor.dispose();
    }
  }
}
