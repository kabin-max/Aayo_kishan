import 'package:flutter/widgets.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

/// The first letter of a name. The app stores no photos of people.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.size = 48});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const ShapeDecoration(
          color: KisanColors.tintStrong,
          shape: CircleBorder(side: kisanBorder),
        ),
        child: Text(
          // `characters` keeps a Devanagari letter and its vowel sign together.
          trimmed.isEmpty ? '' : trimmed.characters.first,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: 'Mukta',
            fontSize: size * 0.42,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: KisanColors.sindoor,
          ),
        ),
      ),
    );
  }
}
