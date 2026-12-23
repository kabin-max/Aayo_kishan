import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/device/photo_picker.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';

/// Takes or chooses the photo of the produce.
class FarmerPhotoField extends StatelessWidget {
  const FarmerPhotoField({
    super.key,
    required this.photo,
    required this.busy,
    required this.onPick,
  });

  final Uint8List? photo;

  /// While the photo is made smaller.
  final bool busy;
  final ValueChanged<PhotoSource> onPick;

  Future<void> _change(BuildContext context) async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.lg),
          child: _SourceButtons(
            onPick: (source) => Navigator.pop(context, source),
          ),
        ),
      ),
    );
    if (source != null) onPick(source);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photo = this.photo;
    if (photo == null) {
      return KisanCard(
        tinted: true,
        child: _SourceButtons(busy: busy, onPick: onPick),
      );
    }
    return KisanCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 176,
            child: Image.memory(
              photo,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              semanticLabel: l10n.photoLabel,
              errorBuilder: (context, _, _) => const ColoredBox(
                color: KisanColors.tintStrong,
                child: Icon(
                  Icons.image_not_supported_outlined,
                  size: 32,
                  color: KisanColors.inkSoft,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: KisanButton(
              label: l10n.photoChange,
              icon: Icons.photo_camera_outlined,
              kind: KisanButtonKind.secondary,
              busy: busy,
              onPressed: () => _change(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceButtons extends StatelessWidget {
  const _SourceButtons({required this.onPick, this.busy = false});

  final ValueChanged<PhotoSource> onPick;
  final bool busy;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gap.md,
    children: [
      KisanButton(
        label: context.l10n.photoTake,
        icon: Icons.photo_camera_outlined,
        kind: KisanButtonKind.secondary,
        busy: busy,
        onPressed: () => onPick(PhotoSource.camera),
      ),
      KisanButton(
        label: context.l10n.photoChoose,
        icon: Icons.photo_library_outlined,
        kind: KisanButtonKind.secondary,
        onPressed: busy ? null : () => onPick(PhotoSource.gallery),
      ),
    ],
  );
}
