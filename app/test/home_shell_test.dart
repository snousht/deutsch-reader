// The Stories | Flashcards bottom tab bar (Conor, 9 Dec 2026).
import 'package:deutsch_reader/core/theme/theme.dart';
import 'package:deutsch_reader/features/common/gild.dart';
import 'package:deutsch_reader/features/home/home_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/helpers.dart';

void main() {
  setUp(() => homeTab.value = HomeTab.stories);
  tearDown(() => homeTab.value = HomeTab.stories);

  const shell = HomeShell(
    stories: Scaffold(body: Text('stories here')),
    flashcards: Scaffold(body: Text('cards here')),
  );

  testWidgets('opens on Reading; the gold marker sits over the current tab', (t) async {
    await pumpScreen(t, shell);
    expect(find.text('stories here'), findsOneWidget);
    expect(find.text('cards here'), findsNothing, reason: 'Flashcards is built when first opened');
    expect(find.descendant(of: find.byKey(const ValueKey('tab-stories')), matching: find.byType(GoldLeaf)),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tab-flashcards')), matching: find.byType(GoldLeaf)),
        findsNothing);
  });

  testWidgets('tapping Flashcards switches tabs and keeps Reading alive; homeTab switches back', (t) async {
    await pumpScreen(t, shell);
    await t.tap(find.byKey(const ValueKey('tab-flashcards')));
    await t.pumpAndSettle();
    expect(homeTab.value, HomeTab.flashcards);
    expect(find.text('cards here'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tab-flashcards')), matching: find.byType(GoldLeaf)),
        findsOneWidget);
    homeTab.value = HomeTab.stories; // what "Back to reading" does after a card session
    await t.pumpAndSettle();
    expect(find.text('stories here'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('tab-stories')), matching: find.byType(GoldLeaf)),
        findsOneWidget);
  });

  testWidgets('two tabs: Reading and Flashcards, no Writing', (t) async {
    final handle = t.ensureSemantics();
    await pumpScreen(t, shell);
    expect(find.text('Reading'), findsOneWidget);
    expect(find.text('Flashcards'), findsOneWidget);
    expect(find.text('Writing'), findsNothing);
    expect(find.bySemanticsLabel('Reading tab'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the tab bar is hidden on screens pushed over it', (t) async {
    await pumpScreen(t, shell);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('reading'))));
    await t.pumpAndSettle();
    expect(find.text('reading'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-stories')), findsNothing);
  });

  testWidgets('large text on a small phone: no overflow', (t) async {
    await pumpScreen(t, shell, size: phoneSmall, textScale: largeText);
    expectNoOverflow(t);
    expect(t.getSize(find.byType(DongpoTabBar)).height, greaterThanOrEqualTo(Sizes.tabBar));
  });
}
