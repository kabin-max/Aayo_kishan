import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';

/// A farmer's photo from the server, filling its box. It is decoded at the
/// size shown, which saves memory on cheap phones.
class ProducePhoto extends StatelessWidget {
  const ProducePhoto({super.key, required this.url, required this.label});

  final String? url;

  /// The produce name, read aloud by screen readers.
  final String label;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    if (url == null) return _placeholder();
    return LayoutBuilder(
      builder: (context, box) => Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: label,
        cacheWidth: box.maxWidth.isFinite
            ? (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round()
            : null,
        frameBuilder: (context, child, frame, wasSynchronous) =>
            frame == null && !wasSynchronous
            ? const ColoredBox(
                color: KisanColors.skeleton,
                child: SizedBox.expand(),
              )
            : child,
        errorBuilder: (context, _, _) => _placeholder(),
      ),
    );
  }

  Widget _placeholder() => Semantics(
    label: label,
    child: const ColoredBox(
      color: KisanColors.tintStrong,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 32,
          color: KisanColors.inkSoft,
        ),
      ),
    ),
  );
}
