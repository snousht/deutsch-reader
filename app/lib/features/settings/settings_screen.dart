import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/learner_store.dart';
import '../../core/theme/theme.dart';
import '../common/gild.dart';
import '../common/layout.dart';
import 'credits_screen.dart';

/// Display, level, audio and flashcard settings live here, off the reading path.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LearnerStore>();
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final roomy = hasRoomForTicks(context);
    final genders = context.genders;
    Widget header(String text) =>
        Padding(
            padding: const EdgeInsets.fromLTRB(Space.x4, Space.x6, Space.x4, Space.x1),
            child: Text(text, style: t.titleSmall?.copyWith(color: context.dc.accent)));

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      // Flat rows (9 Dec 2026): each section's rows sit on one flat panel under its gold label.
      body: ListTileTheme.merge(
        tileColor: context.dc.surface,
        child: ListView(children: [
        header('Reading'),
        ListTile(
          title: const Text('Text size'),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SegmentedButton<int>(
              key: const Key('reader-size'),
              showSelectedIcon: roomy,
              segments: [
                for (var i = 0; i < DongpoType.readerSizes.length; i++)
                  ButtonSegment(
                      value: i, label: Text(const ['S', 'M', 'L', 'XL'][i]), tooltip: DongpoType.readerSizeNames[i]),
              ],
              selected: {s.readerSize},
              onSelectionChanged: (v) => s.setReaderSize(v.first),
            ),
            const SizedBox(height: Space.x2),
            // A sample at the chosen size, so the learner sees the change without opening a story.
            Text('Heute fährt Tom mit dem Bus nach Laboe.',
                key: const Key('reader-size-sample'),
                style: context.type.forReaderSize(s.readerSize).reader.copyWith(color: cs.onSurface)),
          ]),
        ),
        ListTile(
          title: const Text('Layout'),
          subtitle: SegmentedButton<bool>(
            showSelectedIcon: roomy,
            segments: const [
              ButtonSegment(value: true, label: Text('Paragraphs')),
              ButtonSegment(value: false, label: Text('Line by line')),
            ],
            selected: {s.paragraphLayout},
            onSelectionChanged: (v) => s.setParagraphLayout(v.first),
          ),
        ),
        GildedSwitchTile(
          key: const Key('gender-colours'),
          title: const Text('Gender colours'),
          subtitle: const Text('Colour nouns in the story by gender. Word cards always show them.'),
          value: s.genderColours,
          onChanged: s.setGenderColours,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.x4, 0, Space.x4, Space.x2),
          child: ExcludeSemantics(
            child: Wrap(spacing: Space.x4, runSpacing: Space.x1, children: [
              for (final (label, colour) in [
                ('der', genders.der),
                ('die', genders.die),
                ('das', genders.das),
                ('plural', genders.plural),
              ])
                Text(label, style: t.bodyLarge?.copyWith(color: colour, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
        header('Level'),
        ListTile(
          subtitle: Padding(
            padding: const EdgeInsets.only(top: Space.x2),
            child: Wrap(spacing: Space.x2, runSpacing: Space.x1, children: [
              for (var l = 1; l <= 2; l++)
                ChoiceChip(
                  key: ValueKey('level-$l'),
                  label: Text(l == 1 ? 'A1' : 'A2'),
                  selected: s.level == l,
                  onSelected: (_) => s.setLevel(l),
                ),
            ]),
          ),
        ),
        header('Audio'),
        ListTile(
          title: const Text('Speaking speed'),
          trailing: Text('${s.ttsSpeed.toStringAsFixed(1)}×'),
          subtitle: Slider(
            min: 0.6,
            max: 1.2,
            divisions: 6,
            value: s.ttsSpeed.clamp(0.6, 1.2),
            label: '${s.ttsSpeed.toStringAsFixed(1)}×',
            semanticFormatterCallback: (v) => '${v.toStringAsFixed(1)} times',
            onChanged: (v) => s.setTtsSpeed(double.parse(v.toStringAsFixed(1))),
          ),
        ),
        header('Flashcards'),
        ListTile(
          key: const Key('new-cards-a-day'),
          title: const Text('New cards a day'),
          trailing: Text('${s.newCardsPerDay}'),
          subtitle: Slider(
            min: 5,
            max: 20,
            divisions: 15,
            value: s.newCardsPerDay.toDouble(),
            label: '${s.newCardsPerDay}',
            semanticFormatterCallback: (v) => '${v.round()} new cards a day',
            onChanged: (v) => s.setNewCardsPerDay(v.round()),
          ),
        ),
        header('About'),
        ListTile(
          title: const Text('About and credits'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CreditsScreen())),
        ),
        const SizedBox(height: Space.x6),
      ]),
      ),
    );
  }
}
