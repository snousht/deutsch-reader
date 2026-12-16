import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/learner_store.dart';
import '../../core/theme/theme.dart';
import '../guide/guide_avatar.dart';

/// Two taps to the first story: level, then up to 3 interests.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

const interestChips = [
  ('food', 'Food'), ('travel', 'Travel'), ('history', 'History'), ('science', 'Science'),
  ('tech', 'Technology'), ('scifi', 'Sci-fi'), ('sea', 'Ships and the sea'), ('trains', 'Trains'),
  ('culture', 'Culture'), ('wildlife', 'Wildlife'), ('family', 'Family & memory'),
];

/// Onboarding choices: -1 new to German, 0 not sure, 1 A1, 2 A2.
const _newToGerman = -1, _notSure = 0;

class _OnboardingScreenState extends State<OnboardingScreen> {
  int? level;
  final picked = <String>{};

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final ready = level != null && picked.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.x5, Space.x6, Space.x5, Space.clearBottomButton),
          children: [
            const GuideAvatar(size: AvatarSize.hero, line: 'Willkommen! I’m $guideName. Two small choices, then we read.'),
            const SizedBox(height: Space.x7),
            Text('Your level', style: t.titleMedium),
            const SizedBox(height: Space.x2),
            Wrap(spacing: Space.x2, runSpacing: Space.x2, children: [
              ChoiceChip(
                  key: const Key('level-new'),
                  label: const Text('New to German'),
                  selected: level == _newToGerman,
                  onSelected: (_) => setState(() => level = _newToGerman)),
              for (final l in [1, 2])
                ChoiceChip(
                    key: Key('level-$l'),
                    label: Text(l == 1 ? 'A1 · beginner' : 'A2 · elementary'),
                    selected: level == l,
                    onSelected: (_) => setState(() => level = l)),
              ChoiceChip(
                  label: const Text('Not sure'),
                  selected: level == _notSure,
                  onSelected: (_) => setState(() => level = _notSure)),
            ]),
            if (level == _newToGerman || level == _notSure) ...[
              const SizedBox(height: Space.x2),
              Text('We’ll start at A1. You can change this in Settings.',
                  style: t.bodySmall?.copyWith(color: c.inkMuted)),
            ],
            const SizedBox(height: Space.x6),
            Text('What do you like? Pick up to 3.', style: t.titleMedium),
            const SizedBox(height: Space.x2),
            Wrap(spacing: Space.x2, runSpacing: Space.x2, children: [
              for (final (id, label) in interestChips)
                FilterChip(
                  label: Text(label),
                  selected: picked.contains(id),
                  onSelected: (on) => setState(() {
                    if (on && picked.length < 3) {
                      picked.add(id);
                    } else {
                      picked.remove(id);
                    }
                  }),
                ),
            ]),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(Space.x4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.x2),
              child: Text(
                  level == null ? 'Pick a level and an interest.' : 'Pick an interest.',
                  key: const Key('start-hint'),
                  style: t.bodySmall?.copyWith(color: c.inkMuted)),
            ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall), backgroundColor: c.primary),
            onPressed: !ready
                ? null
                : () => context.read<LearnerStore>().completeOnboarding(
                      level: level! < 1 ? 1 : level!,
                      interests: picked.toList(),
                    ),
            child: const Text('Start reading'),
          ),
        ]),
      ),
    );
  }
}
