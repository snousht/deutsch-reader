import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme.dart';
import '../guide/guide_avatar.dart';

class _Credit {
  const _Credit(this.name, this.licence, this.body, [this.url]);
  final String name;
  final String licence;
  final String body;
  final String? url;
}

const _credits = <_Credit>[
  _Credit(
    'German word data',
    'CC BY-SA 4.0',
    'German word data: Wiktionary contributors, CC BY-SA 4.0, extracted by Wiktextract (Tatu Ylonen, '
        'kaikki.org); edited for brevity.',
    'https://kaikki.org/dictionary/German/',
  ),
  _Credit(
    'Word levels',
    '© Goethe-Institut',
    'A1/A2 level tags follow the Goethe-Institut word lists Start Deutsch 1 / Goethe-Zertifikat A1 and A2 '
        '(© Goethe-Institut).',
  ),
  _Credit(
    'Portrait',
    'Supplied for this app',
    'The portrait of $guideName, your reading guide.',
  ),
  _Credit(
    'Read-aloud voice',
    'Microsoft neural voice',
    'Story audio is a German neural voice, made once on a PC and shipped with the app.',
  ),
  _Credit(
    'Fraunces',
    'SIL Open Font License 1.1',
    'The title typeface, by Undercase Type (Phaedra Charles and Flavia Zimbardi). '
        'Copyright 2018 The Fraunces Project Authors. The licence ships with the app.',
    'https://github.com/undercasetype/Fraunces',
  ),
  _Credit(
    'Source Sans 3',
    'SIL Open Font License 1.1',
    'The text typeface, by Paul D. Hunt for Adobe. Copyright 2010-2024 Adobe, with Reserved Font Name '
        '‘Source’. The licence ships with the app.',
    'https://github.com/adobe-fonts/source-sans',
  ),
  _Credit(
    'Flutter and packages',
    'Various open source licences',
    'This app is built with Flutter and a number of open source packages. Their licences are listed in full below.',
  ),
];

/// Data licences and attribution. Off the reading path.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About and credits')),
      body: ListView(
        padding: const EdgeInsets.all(Space.x4),
        children: [
          Text('Deutsch', style: t.titleLarge),
          const SizedBox(height: Space.x1),
          Text('Version 0.1.0', style: t.bodySmall),
          const SizedBox(height: Space.x4),
          Text(
            'Deutsch stands on the work of others. Thank you to everyone who made these resources open.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: Space.x4),
          for (final c in _credits)
            Card(
              margin: const EdgeInsets.only(bottom: Space.x3),
              child: Padding(
                padding: const EdgeInsets.all(Space.x4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: t.titleMedium),
                  const SizedBox(height: Space.x0_5),
                  Text(c.licence, style: t.labelMedium),
                  const SizedBox(height: Space.x2),
                  Text(c.body, style: t.bodyMedium),
                  if (c.url != null) ...[
                    const SizedBox(height: Space.x2),
                    SelectableText(c.url!, style: t.bodySmall),
                  ],
                ]),
              ),
            ),
          const SizedBox(height: Space.x1),
          OutlinedButton.icon(
            icon: const Icon(Icons.description_outlined),
            label: const Text('Package licences'),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'Deutsch',
              applicationVersion: '0.1.0',
            ),
          ),
        ],
      ),
    );
  }
}
