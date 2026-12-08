import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kt_sustainability/app.dart';
import 'package:kt_sustainability/core/theme/app_theme.dart';
import 'package:kt_sustainability/features/leaderboard/leaderboard_screen.dart';
import 'package:kt_sustainability/features/scan/scan_flow_screens.dart';
import 'package:kt_sustainability/features/scan/scan_services.dart';
import 'package:kt_sustainability/features/scan/waste_classifier.dart';
import 'package:material_ui/material_ui.dart';

void setViewport(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
}

/// A 1x1 PNG.
final photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class FakePhotos implements PhotoSource {
  FakePhotos({this.hasCamera = true, this.result, this.error});
  @override
  final bool hasCamera;
  final Uint8List? result;
  final Object? error;

  @override
  Future<Uint8List?> takePhoto() async => error == null ? result : throw error!;
  @override
  Future<Uint8List?> choosePhoto() => takePhoto();
}

class FakeClassifier implements WasteClassifier {
  FakeClassifier(this.onClassify);
  final Future<Classification> Function() onClassify;
  int calls = 0;

  @override
  Future<Classification> classify(Uint8List photo) {
    calls++;
    return onClassify();
  }
}

Widget withServices(
  Widget child, {
  PhotoSource? photos,
  WasteClassifier? classifier,
}) => ScanServices(
  photos: photos ?? FakePhotos(result: photo),
  classifier:
      classifier ??
      FakeClassifier(
        () async => const Classification(WasteCategory.recyclable, 0.97),
      ),
  child: child,
);

Future<void> pumpPhotoScreen(
  WidgetTester tester, {
  PhotoSource? photos,
  WasteClassifier? classifier,
}) async {
  setViewport(tester, const Size(393, 1200));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    withServices(
      MaterialApp(theme: AppTheme.dark, home: const PhotoSelectionScreen()),
      photos: photos,
      classifier: classifier,
    ),
  );
}

void main() {
  final mobileSizes = <Size>[
    const Size(375, 667),
    const Size(393, 852),
    const Size(400, 770),
    const Size(430, 932),
  ];

  testWidgets('dashboard is responsive at reviewed mobile sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in mobileSizes) {
      setViewport(tester, size);
      await tester.pumpWidget(withServices(const KtSustainabilityApp()));
      await tester.pump();

      expect(find.text('Sustainability'), findsOneWidget);
      expect(find.text('Your Points'), findsOneWidget);
      expect(find.text('Verified Scans'), findsOneWidget);
      expect(find.text('Start Scanning'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Failed at $size');
    }
  });

  testWidgets('dashboard uses honest integration placeholders', (tester) async {
    setViewport(tester, const Size(400, 770));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(withServices(const KtSustainabilityApp()));

    expect(find.text('Not yet tracked'), findsNWidgets(2));
    expect(find.text('Available after KTP Life integration'), findsNWidgets(2));
    expect(find.text('PLACEHOLDER'), findsOneWidget);
    expect(find.text('Jordan M.'), findsNothing);
    expect(find.text('Alpha Beta'), findsNothing);
  });

  testWidgets('primary scan action opens the guided flow', (tester) async {
    setViewport(tester, const Size(375, 667));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(withServices(const KtSustainabilityApp()));

    await tester.tap(find.byKey(const Key('start-scanning-button')));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Add a photo'), findsOneWidget);
    expect(find.text('Take photo'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
  });

  testWidgets('scan and verification screens fit the smallest viewport', (
    tester,
  ) async {
    setViewport(tester, const Size(375, 667));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final screens = <Widget>[
      const ScanIntroductionScreen(),
      const PhotoSelectionScreen(),
      for (final category in WasteCategory.values) ...[
        ClassificationResultScreen(
          photo: photo,
          result: Classification(category, 0.95),
        ),
        DisposalInstructionsScreen(category: category),
      ],
      UnsureResultScreen(photo: photo),
      const SecondPhotoScreen(),
      const VerificationResultScreen(),
      const LeaderboardScreen(),
    ];

    for (final screen in screens) {
      await tester.pumpWidget(
        withServices(MaterialApp(theme: AppTheme.dark, home: screen)),
      );
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: '${screen.runtimeType} overflowed',
      );
    }
  });

  testWidgets('leaderboard shows empty states for both categories', (
    tester,
  ) async {
    setViewport(tester, const Size(393, 852));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const LeaderboardScreen()),
    );

    expect(find.text('No individual rankings yet'), findsOneWidget);
    await tester.tap(find.text('Pledge class'));
    await tester.pump();
    expect(find.text('No pledge class rankings yet'), findsOneWidget);
    expect(find.text('0 pts'), findsNothing);
  });

  testWidgets('a confident result leads to guidance for its category', (
    tester,
  ) async {
    await pumpPhotoScreen(
      tester,
      classifier: FakeClassifier(
        () async => const Classification(WasteCategory.organic, 0.999),
      ),
    );
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(find.text('Organic'), findsOneWidget);
    expect(find.text('99% confident'), findsOneWidget);

    await tester.tap(find.text('Continue to disposal steps'));
    await tester.pumpAndSettle();
    expect(find.text('Use a compost bin'), findsOneWidget);
    expect(find.text('Keep it loose'), findsNothing);
  });

  testWidgets('a low-confidence result asks for another photo, not a label', (
    tester,
  ) async {
    await pumpPhotoScreen(
      tester,
      classifier: FakeClassifier(
        () async => const Classification(WasteCategory.recyclable, 0.89),
      ),
    );
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    expect(find.text('Not sure yet'), findsOneWidget);
    expect(find.text('Recyclable'), findsNothing);

    await tester.tap(find.text('Try another photo'));
    await tester.pumpAndSettle();
    expect(find.text('Add a photo'), findsOneWidget);
  });

  testWidgets('cancelling the picker stays on the photo screen', (
    tester,
  ) async {
    final classifier = FakeClassifier(() async => fail('not reached'));
    await pumpPhotoScreen(tester, photos: FakePhotos(), classifier: classifier);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(classifier.calls, 0);
    expect(find.text('Photo preview'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('denied camera access and failed scans are explained', (
    tester,
  ) async {
    await pumpPhotoScreen(
      tester,
      photos: FakePhotos(
        error: PlatformException(code: 'camera_access_denied'),
      ),
    );
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Camera access is off'), findsOneWidget);

    await pumpPhotoScreen(
      tester,
      classifier: FakeClassifier(() async => throw StateError('bad photo')),
    );
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be checked'), findsOneWidget);
  });

  testWidgets('buttons are disabled while a photo is being checked', (
    tester,
  ) async {
    final pending = Completer<Classification>();
    final classifier = FakeClassifier(() => pending.future);
    await pumpPhotoScreen(tester, classifier: classifier);
    await tester.tap(find.text('Take photo'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    expect(classifier.calls, 1);

    pending.complete(const Classification(WasteCategory.recyclable, 0.95));
    await tester.pumpAndSettle();
    expect(find.text('Review result'), findsOneWidget);
  });

  testWidgets('devices without a camera only offer choosing a photo', (
    tester,
  ) async {
    await pumpPhotoScreen(tester, photos: FakePhotos(hasCamera: false));
    expect(find.text('Take photo'), findsNothing);
    expect(find.text('Choose photo'), findsOneWidget);
  });
}
