import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';

/// Gold-leaf pieces (Conor's 9 Dec 2026 decisions): flat panels with gilded accents, square corners.
/// The gradient is [Gild.gradient]; none of these carry text.

/// A strip of gold leaf: the Continue reading left edge, the Today and flashcard top edges, the selected
/// tab marker.
class GoldLeaf extends StatelessWidget {
  const GoldLeaf({super.key, this.width, this.height});
  final double? width, height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: const DecoratedBox(decoration: BoxDecoration(gradient: Gild.gradient)),
      );
}

/// A flat panel with an optional gold-leaf edge on the left ([leftEdge]) or along the top ([topEdge]).
class GildedPanel extends StatelessWidget {
  const GildedPanel(
      {super.key, required this.child, this.color, this.leftEdge = false, this.topEdge = false, this.padding});
  final Widget child;
  final Color? color;
  final bool leftEdge, topEdge;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final body = padding == null ? child : Padding(padding: padding!, child: child);
    return Material(
      color: color ?? context.dc.surfaceRaised,
      child: Stack(children: [
        body,
        if (leftEdge) const Positioned(left: 0, top: 0, bottom: 0, child: GoldLeaf(width: Sizes.gildEdge)),
        if (topEdge) const Positioned(left: 0, top: 0, right: 0, child: GoldLeaf(height: Sizes.gildTop)),
      ]),
    );
  }
}

/// A progress bar in gold leaf on a [DongpoColors.control] track. Still a [LinearProgressIndicator]
/// underneath, so screen readers hear its value and label as before.
class GildedProgress extends StatelessWidget {
  const GildedProgress(
      {super.key, this.value, this.height = Sizes.gildBar, this.semanticsLabel, this.semanticsValue});
  final double? value;
  final double height;
  final String? semanticsLabel, semanticsValue;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: context.dc.control),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: Gild.gradient.createShader,
            child: LinearProgressIndicator(
              value: value,
              minHeight: height,
              color: Colors.white,
              backgroundColor: Colors.transparent,
              semanticsLabel: semanticsLabel,
              semanticsValue: semanticsValue,
            ),
          ),
        ]),
      );
}

/// A section heading in Fraunces Light with a thin gold-leaf rule running to the edge after it.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(children: [
        // The heading keeps its own width; the rule takes all the rest, to the panel edge.
        // Flexible, so a long heading at large text wraps instead of overflowing.
        Flexible(child: Text(text, style: style ?? Theme.of(context).textTheme.titleMedium)),
        const SizedBox(width: Space.x2_5),
        const Expanded(child: Opacity(opacity: Tint.headingRule, child: GoldLeaf(height: 1))),
      ]);
}

/// A square switch: a [DongpoColors.control] track, gilded when on, with a square thumb.
class GildedSwitch extends StatelessWidget {
  const GildedSwitch({super.key, required this.value});
  final bool value;

  static const double _w = 44, _h = 24, _thumb = 18, _inset = 3;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    return SizedBox(
      width: _w,
      height: _h,
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
              decoration: BoxDecoration(color: value ? null : c.control, gradient: value ? Gild.gradient : null)),
        ),
        AnimatedPositioned(
          duration: Motion.of(context, Motion.quick),
          curve: Motion.ease,
          top: _inset,
          left: value ? _w - _thumb - _inset : _inset,
          child: SizedBox.square(dimension: _thumb, child: ColoredBox(color: value ? c.page : c.inkMuted)),
        ),
      ]),
    );
  }
}

/// A settings row with a [GildedSwitch]. Tapping anywhere on the row toggles it; a screen reader hears
/// one toggle with the title.
class GildedSwitchTile extends StatelessWidget {
  const GildedSwitchTile({super.key, required this.title, this.subtitle, required this.value, required this.onChanged});
  final Widget title;
  final Widget? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: ListTile(
            title: title,
            subtitle: subtitle,
            trailing: ExcludeSemantics(child: GildedSwitch(value: value)),
            onTap: () => onChanged(!value),
          ),
        ),
      );
}

/// A square tick box: [DongpoColors.control] when empty, gold leaf with a dark tick when ticked.
/// Decorative; put the checked state in the row's semantics.
class GildedTick extends StatelessWidget {
  const GildedTick({super.key, required this.ticked, this.size = 24});
  final bool ticked;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: ticked ? null : c.control, gradient: ticked ? Gild.gradient : null),
        child: ticked ? Icon(Icons.check, size: size * .7, color: c.page) : null,
      ),
    );
  }
}
