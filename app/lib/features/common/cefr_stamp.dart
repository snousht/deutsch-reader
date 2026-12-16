import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';

/// The word's CEFR level (A1 or A2) as a seal-red stamp, set at a slight tilt, as in the approved
/// preview (previews/german-reader.html). Decorative: the row it sits in already says the level.
class CefrStamp extends StatelessWidget {
  const CefrStamp({super.key, required this.level, this.size = Sizes.stampHeight});

  /// "A1" or "A2".
  final String level;
  final double size;

  static bool canDraw(String? level) => level == 'A1' || level == 'A2';

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -4 * math.pi / 180,
        child: Container(
          key: ValueKey('cefr-stamp-$level'),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: Gild.sealRed, width: 2.5),
            borderRadius: BorderRadius.circular(size * .12),
          ),
          child: Text(level,
              textScaler: TextScaler.noScaling,
              style: TextStyle(color: Gild.sealRed, fontWeight: FontWeight.w700, fontSize: size * .37)),
        ),
      ),
    );
  }
}
