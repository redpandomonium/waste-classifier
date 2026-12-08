import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_litert/flutter_litert.dart';

/// The model's classes, in output order (see `models/labels.txt`).
enum WasteCategory {
  organic('Organic'),
  recyclable('Recyclable');

  const WasteCategory(this.label);
  final String label;
}

class Classification {
  const Classification(this.category, this.confidence);

  /// Below this the app asks for another photo instead of showing a label.
  /// Same default as the confidence gate in `dashboard/app.py`.
  static const minimumConfidence = 0.90;

  final WasteCategory category;
  final double confidence;

  bool get isConfident => confidence >= minimumConfidence;
}

abstract interface class WasteClassifier {
  /// Classifies an encoded photo (JPEG, PNG, HEIC where the OS supports it).
  Future<Classification> classify(Uint8List photo);
}

/// Runs the bundled TF Lite model on the device.
class TfliteWasteClassifier implements WasteClassifier {
  static const modelAsset = 'assets/models/waste_classifier.tflite';

  Interpreter? _interpreter;
  Future<void> _lastRun = Future.value();

  @override
  Future<Classification> classify(Uint8List photo) {
    // One interpreter cannot run two photos at once, so calls wait their turn.
    final run = _lastRun.then((_) => _classify(photo));
    _lastRun = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<Classification> _classify(Uint8List photo) async {
    final interpreter = _interpreter ??= await Interpreter.fromAsset(
      modelAsset,
    );
    final (pixels, width, height) = await _decode(photo);
    final probabilities = await compute(_infer, (
      address: interpreter.address,
      pixels: pixels,
      width: width,
      height: height,
    ));
    final best = probabilities[0] >= probabilities[1] ? 0 : 1;
    return Classification(WasteCategory.values[best], probabilities[best]);
  }
}

/// Decodes to RGBA with the platform codec, which also applies EXIF rotation.
Future<(Uint8List, int, int)> _decode(Uint8List photo) async {
  final codec = await ui.instantiateImageCodec(photo);
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return (data!.buffer.asUint8List(), image.width, image.height);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

typedef _InferenceRequest = ({
  int address,
  Uint8List pixels,
  int width,
  int height,
});

List<double> _infer(_InferenceRequest request) {
  final input = resizeToModelInput(
    request.pixels,
    request.width,
    request.height,
  );
  final output = [List.filled(WasteCategory.values.length, 0.0)];
  Interpreter.fromAddress(request.address)
      .run(input.buffer.asUint8List(), output);
  return output.first;
}

const modelImageSize = 224;

/// Resizes RGBA pixels to a [size] x [size] RGB float image, values 0-255.
///
/// Matches `tf.image.resize` (bilinear, half-pixel centres, no antialiasing),
/// which the model was trained with. Scaling is built into the model.
@visibleForTesting
Float32List resizeToModelInput(
  Uint8List rgba,
  int width,
  int height, {
  int size = modelImageSize,
}) {
  final result = Float32List(size * size * 3);
  final columns = [for (var x = 0; x < size; x++) _sample(x, width, size)];
  var i = 0;
  for (var y = 0; y < size; y++) {
    final (top, bottom, dy) = _sample(y, height, size);
    for (final (left, right, dx) in columns) {
      final topLeft = (top * width + left) * 4;
      final topRight = (top * width + right) * 4;
      final bottomLeft = (bottom * width + left) * 4;
      final bottomRight = (bottom * width + right) * 4;
      for (var c = 0; c < 3; c++) {
        final a = rgba[topLeft + c] * (1 - dx) + rgba[topRight + c] * dx;
        final b = rgba[bottomLeft + c] * (1 - dx) + rgba[bottomRight + c] * dx;
        result[i++] = a * (1 - dy) + b * dy;
      }
    }
  }
  return result;
}

/// The two source pixels to blend for output pixel [index], and the weight of
/// the second.
(int, int, double) _sample(int index, int sourceSize, int targetSize) {
  final position = (index + 0.5) * sourceSize / targetSize - 0.5;
  final lower = position.floor();
  return (
    lower.clamp(0, sourceSize - 1),
    (lower + 1).clamp(0, sourceSize - 1),
    position - lower,
  );
}
