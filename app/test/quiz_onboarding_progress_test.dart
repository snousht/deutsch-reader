import 'package:deutsch_reader/core/data/flashcard_store.dart';
import 'package:deutsch_reader/features/onboarding/onboarding_screen.dart';
import 'package:deutsch_reader/features/progress/progress_screen.dart';
import 'package:deutsch_reader/features/quiz/quiz_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/helpers.dart';

void main() {
  setUp(() => rootBundle.clear());

  test('quiz verdicts are kind at every score', () {
    expect(quizVerdict(3, 3).line, 'Sehr gut! Every answer right.');
    expect(quizVerdict(2, 3).line, 'Good reading. The rest will come.');
    expect(quizVerdict(0, 3).line, 'Read it again. It gets easier.');
  });

  testWidgets('quiz: German questions, a word in a question glosses, all right gives Sehr gut', (t) async {
    final story = sampleStory();
    final learner = await pumpScreen(t, QuizScreen(story: story));
    expect(find.text('Quiz 1/3'), findsOneWidget);
    await t.tap(find.text('kommt').hitTestable());
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('quiz-gloss')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('quiz-gloss')), matching: find.text('kommen')), findsOneWidget);
    for (var q = 0; q < story.quiz.length; q++) {
      await tapVisible(t, find.byKey(ValueKey('opt${story.quiz[q].answer}')));
      await tapVisible(t, find.text(q == story.quiz.length - 1 ? 'See result' : 'Next'));
    }
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Sehr gut! Every answer right.'), findsOneWidget);
    expect(learner.quizScores[story.id], 3);
  });

  testWidgets('onboarding: English levels and interests, then done', (t) async {
    final learner = await pumpScreen(t, const OnboardingScreen());
    expect(find.textContaining('Baron von Purbus'), findsOneWidget);
    expect(find.text('New to German'), findsOneWidget);
    expect(find.text('A1 · beginner'), findsOneWidget);
    expect(find.text('A2 · elementary'), findsOneWidget);
    await tapVisible(t, find.byKey(const Key('level-2')));
    await tapVisible(t, find.text('Food'));
    await tapVisible(t, find.text('Start reading'));
    expect(learner.onboarded, isTrue);
    expect(learner.level, 2);
  });

  testWidgets('progress counts A1 coverage and words read, by CEFR level', (t) async {
    final store = FlashcardStore(MemoryFlashcardPersistence());
    final deck = [
      for (final w in ['Brot', 'Bus', 'Meer', 'Tag'])
        FlashCard(word: w, deck: FlashDeck.a1, head: w, gloss: 'g'),
    ];
    await pumpScreen(
      t,
      ProgressScreen(loadDeck: () async => deck, loadLevels: () async => {sampleId: 2}),
      providers: [ChangeNotifierProvider<FlashcardStore>.value(value: store)],
    );
    await t.scrollUntilVisible(find.text('A1 coverage'), 200);
    expect(find.text('A1 coverage'), findsOneWidget);
    await t.scrollUntilVisible(find.text('words read'), 200);
    expect(find.text('words read'), findsOneWidget);
    expect(find.textContaining('HSK'), findsNothing);
    expect(find.textContaining('characters'), findsNothing);
  });
}
