import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_components.dart';
import 'scan_services.dart';
import 'waste_classifier.dart';

void _open(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

class ScanIntroductionScreen extends StatelessWidget {
  const ScanIntroductionScreen({super.key});
  @override
  Widget build(BuildContext context) => ScreenShell(
    title: 'Scan Waste',
    subtitle: 'Learn where an item belongs before you dispose of it.',
    child: Column(
      children: [
        const _HeroIcon(icon: Icons.recycling_rounded),
        const SizedBox(height: 22),
        const AppCard(
          child: Column(
            children: [
              _Step(
                number: '1',
                text: 'Choose or take a clear photo of one waste item.',
              ),
              SizedBox(height: 20),
              _Step(
                number: '2',
                text: 'See whether it looks organic or recyclable, and how to dispose of it.',
              ),
              SizedBox(height: 20),
              _Step(
                number: '3',
                text: 'Submit a second mock photo to preview verification.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Photos are classified on your device and never uploaded. Verification and points are not active yet.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 22),
        FilledButton(
          onPressed: () => _open(context, const PhotoSelectionScreen()),
          child: const Text('Get started'),
        ),
      ],
    ),
  );
}

class PhotoSelectionScreen extends StatefulWidget {
  const PhotoSelectionScreen({super.key});
  @override
  State<PhotoSelectionScreen> createState() => _PhotoSelectionScreenState();
}

class _PhotoSelectionScreenState extends State<PhotoSelectionScreen> {
  Uint8List? _photo;
  String? _error;
  bool _busy = false;

  Future<void> _scan(Future<Uint8List?> Function() pickPhoto) async {
    final classifier = ScanServices.of(context).classifier;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await pickPhoto();
      if (photo == null || !mounted) return;
      setState(() => _photo = photo);
      final result = await classifier.classify(photo);
      // Skip the result if the user has already left this screen.
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      _open(
        context,
        result.isConfident
            ? ClassificationResultScreen(photo: photo, result: result)
            : UnsureResultScreen(photo: photo),
      );
    } catch (error, stack) {
      debugPrint('Scan failed: $error\n$stack');
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _messageFor(Object error) => switch (error) {
    PlatformException(
      code: 'camera_access_denied' || 'camera_access_restricted',
    ) =>
      'Camera access is off. Turn it on in Settings, or choose a photo instead.',
    PlatformException(code: 'photo_access_denied') =>
      'Photo access is off. Turn it on in Settings to choose a photo.',
    _ when kIsWeb => 'Scanning does not work in the browser. Use the app.',
    _ => 'That photo could not be checked. Please try another one.',
  };

  @override
  Widget build(BuildContext context) {
    final photos = ScanServices.of(context).photos;
    return ScreenShell(
      title: 'Add a photo',
      subtitle: 'Center one item and keep the background clear.',
      child: Column(
        children: [
          if (_photo case final photo?)
            _PhotoPreview(photo: photo)
          else
            const _EmptyPreview(),
          const SizedBox(height: 20),
          if (_error case final error?) ...[
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.warning, height: 1.4),
            ),
            const SizedBox(height: 16),
          ],
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
          ],
          if (photos.hasCamera) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _scan(photos.takePhoto),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Take photo'),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _scan(photos.choosePhoto),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose photo'),
          ),
        ],
      ),
    );
  }
}

class ClassificationResultScreen extends StatelessWidget {
  const ClassificationResultScreen({
    required this.photo,
    required this.result,
    super.key,
  });
  final Uint8List photo;
  final Classification result;

  @override
  Widget build(BuildContext context) {
    final guidance = _Guidance.of(result.category);
    return ScreenShell(
      title: 'Review result',
      subtitle: 'Check that this matches your item before you dispose of it.',
      child: Column(
        children: [
          _PhotoPreview(photo: photo, height: 200),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              children: [
                Icon(guidance.icon, color: AppColors.success, size: 38),
                const SizedBox(height: 10),
                Text(
                  result.category.label,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  // Rounded down, so it never claims 100%.
                  '${(result.confidence * 100).floor().clamp(0, 99)}% confident',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFF343434)),
                const SizedBox(height: 12),
                const Text(
                  'The scanner only knows organic and recyclable. Batteries, electronics, chemicals and general trash need their own disposal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => _open(
              context,
              DisposalInstructionsScreen(category: result.category),
            ),
            child: const Text('Continue to disposal steps'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Not right? Try another photo'),
          ),
        ],
      ),
    );
  }
}

/// Shown instead of a label when the model is below the confidence gate.
class UnsureResultScreen extends StatelessWidget {
  const UnsureResultScreen({required this.photo, super.key});
  final Uint8List photo;

  @override
  Widget build(BuildContext context) => ScreenShell(
    title: 'Not sure yet',
    subtitle: 'The scanner could not give a reliable answer for this photo.',
    child: Column(
      children: [
        _PhotoPreview(photo: photo, height: 200),
        const SizedBox(height: 16),
        const AppCard(
          child: Column(
            children: [
              _Instruction(
                icon: Icons.center_focus_strong_rounded,
                title: 'One item, up close',
                detail: 'Fill most of the frame with it.',
              ),
              Divider(height: 28, color: Color(0xFF343434)),
              _Instruction(
                icon: Icons.wb_sunny_outlined,
                title: 'Plain background, good light',
                detail: 'Avoid shadows and clutter.',
              ),
              Divider(height: 28, color: Color(0xFF343434)),
              _Instruction(
                icon: Icons.help_outline_rounded,
                title: 'Still not sure?',
                detail: 'Go by the label on the item or the bin.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Try another photo'),
        ),
      ],
    ),
  );
}

class DisposalInstructionsScreen extends StatelessWidget {
  const DisposalInstructionsScreen({required this.category, super.key});
  final WasteCategory category;

  @override
  Widget build(BuildContext context) => ScreenShell(
    title: 'Dispose responsibly',
    subtitle: 'General steps for ${category.label.toLowerCase()} items.',
    child: Column(
      children: [
        AppCard(
          child: Column(
            children: [
              for (final (i, step) in _Guidance.of(category).steps.indexed) ...[
                if (i > 0) const Divider(height: 28, color: Color(0xFF343434)),
                step,
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Rules differ by municipality. Local signs and labels come first.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => _open(context, const SecondPhotoScreen()),
          child: const Text('Preview verification'),
        ),
      ],
    ),
  );
}

class SecondPhotoScreen extends StatelessWidget {
  const SecondPhotoScreen({super.key});
  @override
  Widget build(BuildContext context) => ScreenShell(
    title: 'Show the disposal',
    subtitle: 'A future phase will verify disposal with a second photo.',
    child: Column(
      children: [
        const _HeroIcon(icon: Icons.add_a_photo_outlined),
        const SizedBox(height: 24),
        const AppCard(
          child: Text(
            'Continue with a simulated submission. No photo is taken, stored, or uploaded.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => _open(context, const VerificationResultScreen()),
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Simulate second photo'),
        ),
      ],
    ),
  );
}

class VerificationResultScreen extends StatelessWidget {
  const VerificationResultScreen({super.key});
  @override
  Widget build(BuildContext context) => ScreenShell(
    title: 'Prototype complete',
    subtitle: 'This demonstrates the intended experience only.',
    child: Column(
      children: [
        const _HeroIcon(
          icon: Icons.check_circle_outline_rounded,
          color: AppColors.success,
        ),
        const SizedBox(height: 24),
        const AppCard(
          child: Column(
            children: [
              MockBadge(),
              SizedBox(height: 16),
              Text(
                'Sample verification result',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 8),
              Text(
                'No disposal was verified and no points were awarded.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted, height: 1.5),
              ),
              SizedBox(height: 18),
              Text(
                '+0 points',
                style: TextStyle(
                  color: AppColors.blue,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () =>
              Navigator.popUntil(context, (route) => route.isFirst),
          child: const Text('Return to dashboard'),
        ),
      ],
    ),
  );
}

class _Guidance {
  const _Guidance({required this.icon, required this.steps});
  final IconData icon;
  final List<_Instruction> steps;

  static _Guidance of(WasteCategory category) => switch (category) {
    WasteCategory.organic => _organic,
    WasteCategory.recyclable => _recyclable,
  };

  static const _organic = _Guidance(
    icon: Icons.eco_outlined,
    steps: [
      _Instruction(
        icon: Icons.layers_clear_outlined,
        title: 'Remove packaging',
        detail: 'Take off stickers, wrappers, ties and containers.',
      ),
      _Instruction(
        icon: Icons.compost_rounded,
        title: 'Use a compost bin',
        detail: 'Check its sign: some do not take meat, dairy or oil.',
      ),
      _Instruction(
        icon: Icons.delete_outline_rounded,
        title: 'No compost nearby?',
        detail: 'Use the trash. Never put food in recycling.',
      ),
    ],
  );

  static const _recyclable = _Guidance(
    icon: Icons.recycling_rounded,
    steps: [
      _Instruction(
        icon: Icons.water_drop_outlined,
        title: 'Empty and clean',
        detail: 'Rinse containers. Keep paper and cardboard dry.',
      ),
      _Instruction(
        icon: Icons.compress_rounded,
        title: 'Keep it loose',
        detail: 'Do not bag recyclable items.',
      ),
      _Instruction(
        icon: Icons.delete_outline_rounded,
        title: 'Use the right bin',
        detail: 'Confirm the local recycling label first.',
      ),
    ],
  );
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photo, this.height = 250});
  final Uint8List photo;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: Image.memory(
      photo,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      semanticLabel: 'Your photo',
      errorBuilder: (_, _, _) => const _EmptyPreview(),
    ),
  );
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview();
  @override
  Widget build(BuildContext context) => Container(
    height: 250,
    width: double.infinity,
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: Colors.white12),
    ),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.image_outlined, color: AppColors.muted, size: 64),
        SizedBox(height: 12),
        Text(
          'Photo preview',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ],
    ),
  );
}

class _HeroIcon extends StatelessWidget {
  const _HeroIcon({required this.icon, this.color = AppColors.blue});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 112,
    height: 112,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: color, size: 54),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});
  final String number;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 16,
        backgroundColor: AppColors.blue,
        child: Text(
          number,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(color: AppColors.muted, height: 1.4),
        ),
      ),
    ],
  );
}

class _Instruction extends StatelessWidget {
  const _Instruction({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title;
  final String detail;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.blue.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: AppColors.blue),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(
              detail,
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    ],
  );
}
