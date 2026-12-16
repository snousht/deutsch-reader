import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';

/// The reading guide: a grey cat in a blue hussar uniform who greets the learner and says a line at
/// the end of a story. Always a still image (no animation).
///
/// Images: assets/guide/portrait.webp (600x800, the whole painting) and avatar.webp (512x512, the
/// face, shown in a circle), made from Conor's painting. To swap them, replace those two files.

/// The guide's name, wherever the app shows it (Conor, 16 Dec 2026). Change it here only.
const guideName = 'Baron von Purbus';

enum GuidePose { bow, reading, thinking, writing, delighted, sleeping }

/// The round avatar (the cat's face) and the full portrait.
const guideAsset = 'assets/guide/avatar.webp';
const guidePortraitAsset = 'assets/guide/portrait.webp';

/// The image for [pose]. Every pose uses the same image until pose images exist.
String guidePoseAsset(GuidePose pose) => guideAsset;

class GuideAvatar extends StatelessWidget {
  const GuideAvatar(
      {super.key, this.size = AvatarSize.small, this.pose = GuidePose.bow, this.line, this.panel = true});
  final double size;
  final GuidePose pose;
  final String? line;

  /// The line sits in a quiet panel; false sets it beside him as plain text (the library greeting).
  final bool panel;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    // A circle with a gold ring. If the image can't load, the red seal stands in.
    final avatar = SizedBox.square(
      dimension: size,
      child: Image.asset(
        guidePoseAsset(pose),
        key: const Key('guide-image'),
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => GuideSeal(size: size),
        // The ring is gold leaf (9 Dec 2026), drawn inside the circle so the avatar keeps its size.
        frameBuilder: (context, child, frame, sync) => Container(
          padding: const EdgeInsets.all(Sizes.avatarRing),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: Gild.gradient,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: Elevation.sealShadowAlpha),
                  blurRadius: Elevation.sealShadowBlur,
                  offset: Elevation.sealShadowOffset),
            ],
          ),
          child: ClipOval(child: ColoredBox(color: c.surface, child: child)),
        ),
      ),
    );
    // The guide is decoration: a screen reader skips the image and reads the line.
    if (line == null) return ExcludeSemantics(child: avatar);
    return Row(crossAxisAlignment: panel ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
      ExcludeSemantics(child: avatar),
      const SizedBox(width: Space.x3),
      Expanded(child: GuideLine(line!, panel: panel)),
    ]);
  }
}

/// The red seal: the guide's stand-in whenever the image is missing.
class GuideSeal extends StatelessWidget {
  const GuideSeal({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    return Container(
      key: const Key('guide-seal'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(size * Radii.sealFactor),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: Elevation.sealShadowAlpha),
              blurRadius: Elevation.sealShadowBlur,
              offset: Elevation.sealShadowOffset)
        ],
      ),
      alignment: Alignment.center,
      child: Icon(Icons.auto_stories_outlined, color: c.onPrimary, size: size * AvatarSize.glyphFactor),
    );
  }
}

/// The guide's portrait (the onboarding hero). Decorative; the seal stands in if it fails.
class GuidePortrait extends StatelessWidget {
  const GuidePortrait({super.key, this.height = AvatarSize.portrait});
  final double height;

  @override
  Widget build(BuildContext context) {
    final width = height * AvatarSize.portraitAspect;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Image.asset(
          guidePortraitAsset,
          key: const Key('guide-portrait'),
          width: width,
          height: height,
          cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stack) => const GuideSeal(size: AvatarSize.hero),
        ),
      ),
    );
  }
}

/// The guide's words, in a quiet panel (or as plain text beside the avatar).
class GuideLine extends StatelessWidget {
  const GuideLine(this.line, {super.key, this.panel = true});
  final String line;
  final bool panel;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final text = Text(line, style: Theme.of(context).textTheme.bodyLarge);
    if (!panel) return text;
    return Container(
      padding: const EdgeInsets.all(Space.x3_5),
      color: c.surface,
      child: text,
    );
  }
}
