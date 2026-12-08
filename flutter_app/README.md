# KTSustainability app

Flutter app that tells you whether an item is organic or recyclable from a
photo, and how to dispose of it. The model runs on the device; photos are not
uploaded.

```bash
flutter pub get
flutter run
flutter test
```

## What is real and what is not

| Part | Status |
| --- | --- |
| Camera and photo picker | Real |
| Organic / Recyclable label and confidence | Real, from the bundled TF Lite model |
| Disposal steps | General guidance per category, not local rules |
| Second-photo verification, points | Simulated |
| Leaderboard, impact | Placeholders until KTP Life is connected |

Below 90% confidence the app asks for another photo instead of showing a label.
The threshold is `Classification.minimumConfidence` in
`lib/features/scan/waste_classifier.dart`.

Scanning works in the phone and desktop apps, not in a browser. Desktop has no
camera button, only the photo picker.

## Updating the model

Copy `../models/waste_classifier.tflite` to `assets/models/`. A test fails if
the two files differ.
