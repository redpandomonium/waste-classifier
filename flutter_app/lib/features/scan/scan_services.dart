import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'waste_classifier.dart';

abstract interface class PhotoSource {
  bool get hasCamera;

  /// Returns the encoded photo, or null if the user cancelled.
  Future<Uint8List?> takePhoto();
  Future<Uint8List?> choosePhoto();
}

class DevicePhotoSource implements PhotoSource {
  final _picker = ImagePicker();

  @override
  bool get hasCamera => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<Uint8List?> takePhoto() => _pick(ImageSource.camera);

  @override
  Future<Uint8List?> choosePhoto() => _pick(ImageSource.gallery);

  Future<Uint8List?> _pick(ImageSource source) async {
    // The model sees 224x224, so a full-size photo only costs memory.
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }
}

/// Gives the scan screens their camera and classifier; tests pass fakes.
class ScanServices extends InheritedWidget {
  const ScanServices({
    required this.photos,
    required this.classifier,
    required super.child,
    super.key,
  });

  final PhotoSource photos;
  final WasteClassifier classifier;

  static ScanServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScanServices>()!;

  @override
  bool updateShouldNotify(ScanServices oldWidget) =>
      photos != oldWidget.photos || classifier != oldWidget.classifier;
}
