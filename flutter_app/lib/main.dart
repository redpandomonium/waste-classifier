import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'features/scan/scan_services.dart';
import 'features/scan/waste_classifier.dart';

void main() => runApp(
  ScanServices(
    photos: DevicePhotoSource(),
    classifier: TfliteWasteClassifier(),
    child: const KtSustainabilityApp(),
  ),
);
