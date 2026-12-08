import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kt_sustainability/features/scan/waste_classifier.dart';

Future<Uint8List> gradientPng(int width, int height) async {
  final rgba = Uint8List(width * height * 4);
  var i = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      rgba[i++] = x * 255 ~/ (width - 1);
      rgba[i++] = y * 255 ~/ (height - 1);
      rgba[i++] = (x + y) % 256;
      rgba[i++] = 255;
    }
  }
  final decoded = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    decoded.complete,
  );
  final png = await (await decoded.future).toByteData(
    format: ui.ImageByteFormat.png,
  );
  return png!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled model and labels match the shared ones in models/', () {
    expect(
      listEquals(
        File(TfliteWasteClassifier.modelAsset).readAsBytesSync(),
        File('../models/waste_classifier.tflite').readAsBytesSync(),
      ),
      isTrue,
      reason:
          'Copy models/waste_classifier.tflite to flutter_app/assets/models/',
    );
    expect(
      File('../models/labels.txt').readAsLinesSync(),
      WasteCategory.values.map((category) => category.label),
    );
  });

  test('resize matches tf.image.resize', () {
    // A 5x3 RGB image with values (37 * i) % 256, plus alpha.
    final rgba = Uint8List(5 * 3 * 4);
    for (var i = 0; i < 5 * 3 * 3; i++) {
      rgba[i ~/ 3 * 4 + i % 3] = 37 * i % 256;
    }
    // From tf.image.resize(image, [4, 4]).
    const expected = [
      13.875, 50.875, 87.875, 152.625, 93.625, 130.625, //
      131.375, 72.375, 109.375, 174.125, 211.125, 24.125,
      40.75, 77.75, 114.75, 119.5, 120.5, 157.5,
      98.25, 99.25, 136.25, 201.0, 98.0, 51.0,
      73.0, 110.0, 135.0, 115.75, 152.75, 129.75,
      94.5, 131.5, 168.5, 149.25, 46.25, 83.25,
      99.875, 136.875, 141.875, 142.625, 179.625, 56.625,
      121.375, 158.375, 195.375, 36.125, 73.125, 110.125,
    ];
    final actual = resizeToModelInput(rgba, 5, 3, size: 4);
    expect(actual, hasLength(expected.length));
    for (var i = 0; i < expected.length; i++) {
      expect(actual[i], closeTo(expected[i], 0.001), reason: 'value $i');
    }
  });

  // flutter_litert ships its macOS library in the package, so the real model
  // can run in a plain `flutter test` there.
  final skip = Platform.isMacOS ? null : 'needs the macOS LiteRT library';

  test('the real model gives the same answer as Python', () async {
    final classifier = TfliteWasteClassifier();
    final photo = await gradientPng(400, 300);
    // Two at once, to cover queued calls.
    final results = await Future.wait([
      classifier.classify(photo),
      classifier.classify(photo),
    ]);
    for (final result in results) {
      expect(result.category, WasteCategory.recyclable);
      expect(result.confidence, closeTo(0.90027, 0.001));
    }
  }, skip: skip);

  test('a file that is not an image fails, and the next photo works', () async {
    final classifier = TfliteWasteClassifier();
    await expectLater(
      classifier.classify(Uint8List.fromList([1, 2, 3])),
      throwsA(anything),
    );
    final result = await classifier.classify(await gradientPng(400, 300));
    expect(result.category, WasteCategory.recyclable);
  }, skip: skip);
}
