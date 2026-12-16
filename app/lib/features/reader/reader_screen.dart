import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/learner_store.dart';
import '../../core/data/library_repository.dart';
import '../../core/data/reading_timer.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../../services/story_audio.dart';
import '../guide/guide_avatar.dart';
import '../quiz/quiz_screen.dart';
import 'audio_bar.dart';
import 'word_sheet.dart';
import 'word_view.dart';

/// The reader. Tap a word for its card; tap the sentence's translate button to reveal English.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.storyId, this.quizOpener, this.audioController, this.nextEpisodeId});
  final String storyId;

  /// Test hook: supply the controller (the reader then leaves disposing it to the caller).
  final AudioBarController? audioController;

  /// Opens the end-of-story quiz. Null means [openQuiz]; tests inject a recorder. Resolves true (or
  /// QuizExit.story) when the learner chose to read the story again: the reader then stays open.
  final Future<Object?> Function(BuildContext, Story)? quizOpener;

  /// The next episode of this story's series, when there is one: the end of the story and the quiz
  /// result offer "Continue", which opens it.
  final String? nextEpisodeId;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  /// Reading time (decision 12): counts while the reader is open and in front, and stops after
  /// 2 minutes with no scroll or tap.
  late final LearnerStore _learner = context.read<LearnerStore>();
  late final ReadingTimer _timer = ReadingTimer(save: _learner.addReadingTime, clock: LearnerStore.now);

  final revealed = <String>{}; // "p:s" keys with English shown
  final tappedHere = <String>{};
  late final AudioBarController audio =
      widget.audioController ?? AudioBarController(loader: context.read<StoryAudioLoader?>());
  bool _finishing = false;
  late final Future<Story> _story = context.read<LibraryRepository>().story(widget.storyId);

  /// The first word of each sentence carries a key, so read-aloud can scroll the sentence into view.
  final _sentenceKeys = <String, GlobalKey>{};
  GlobalKey _sentenceKey(String k) => _sentenceKeys.putIfAbsent(k, () => GlobalKey(debugLabel: 'sentence-$k'));
  String? _followed;

  /// Remembers how far down the learner got, for "Continue reading" in the library.
  final _scroll = ScrollController();
  bool _placed = false;

  /// Once the story has loaded, return to where the learner left off.
  void _place(Story story, LearnerStore learner) {
    if (_placed) return;
    _placed = true;
    final at = learner.readOffset(story.id);
    if (at <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(at.clamp(0, _scroll.position.maxScrollExtent).toDouble());
    });
  }

  @override
  void initState() {
    super.initState();
    audio.addListener(_follow);
    WidgetsBinding.instance.addObserver(this);
    _timer.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _timer.start();
    } else {
      _timer.pause();
    }
  }

  /// While reading aloud, keep the spoken sentence on screen: when it nears the bottom quarter or
  /// leaves the view, scroll it to a quarter of the way down. A visible sentence leaves the page alone.
  void _follow() {
    final k = audio.activeSentence;
    if (k == _followed) return;
    _followed = k;
    if (k == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || audio.activeSentence != k) return;
      final ctx = _sentenceKeys[k]?.currentContext;
      if (ctx == null) return;
      final box = ctx.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(box);
      final position = Scrollable.maybeOf(ctx)?.position;
      if (box == null || !box.attached || viewport == null || position == null) return;
      final atTop = viewport.getOffsetToReveal(box, 0).offset;
      final atBottom = viewport.getOffsetToReveal(box, 1).offset;
      final margin = position.viewportDimension * 0.25;
      final px = position.pixels;
      if (px <= atTop && px >= atBottom + margin) return;
      final target = (atTop - margin).clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
      if (Motion.reduced(context)) {
        position.jumpTo(target);
      } else {
        position.animateTo(target, duration: Motion.scroll, curve: Motion.ease);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.pause();
    audio.removeListener(_follow);
    _scroll.dispose();
    if (widget.audioController == null) {
      audio.stop();
      audio.dispose();
    } else {
      audio.stop();
    }
    super.dispose();
  }

  /// Tapping a word saves its lemma to review, and to flashcards with the sentence it was met in.
  /// Names make no card and don't count as looked up.
  void _recordTap(Story story, LearnerStore learner, Word w, int p, int s, Sentence sentence) {
    tappedHere.add(w.id);
    if (w.lemma.isName) return;
    learner.tapped(w.id);
    context.read<FlashcardStore?>()?.recordTap(w.lemma, sentence: SentenceRef.of(story.id, p, s, sentence, form: w.text));
  }

  /// Every word seen in the story but not tapped, for the passive known-word model.
  Iterable<String> _untapped(Story story) => story.vocabularyIds.where((id) => !tappedHere.contains(id));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Story>(
      future: _story,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(Space.x6),
                child: Text('This story won’t open. Go back and try again.',
                    textAlign: TextAlign.center),
              ),
            ),
          );
        }
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final story = snap.data!;
        final learner = context.watch<LearnerStore>();
        _place(story, learner);
        final c = context.dc;
        final paras = story.paragraphs;
        return Listener(
          // Any tap or drag on the page is reading activity.
          onPointerDown: (_) => _timer.touch(),
          child: Scaffold(
          appBar: AppBar(title: Text(story.title)),
          bottomNavigationBar: AudioBar(story: story, controller: audio),
          // Not a lazy ListView: a story is short, and read-aloud needs every sentence built to scroll to it.
          // The learner's reader text size applies to the story only, not the app bar or buttons.
          body: Theme(
            data: DongpoTheme.withReaderSize(Theme.of(context), learner.readerSize),
            child: NotificationListener<ScrollEndNotification>(
            onNotification: (n) {
              if (n.depth == 0) learner.setReadOffset(story.id, n.metrics.pixels);
              _timer.touch();
              return false;
            },
            child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(Space.x5, Space.x2, Space.x5, Space.clearAudioBar),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(story.titleEn, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: c.inkMuted)),
              const SizedBox(height: Space.x4),
              for (var p = 0; p < paras.length; p++)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.x5),
                  child: _ParagraphView(
                    story: story,
                    sentences: paras[p],
                    paragraphIndex: p,
                    learner: learner,
                    audio: audio,
                    revealed: revealed,
                    sentenceKey: _sentenceKey,
                    flowing: learner.paragraphLayout,
                    onPlay: (s) => audio.playSentence(story, p, s),
                    onToggleEnglish: (s) => setState(() {
                      final k = '$p:$s';
                      revealed.contains(k) ? revealed.remove(k) : revealed.add(k);
                    }),
                    onWord: (w, s, sentence) {
                      setState(() => _recordTap(story, learner, w, p, s, sentence));
                      showWordSheet(context, word: w, sentence: sentence);
                    },
                  ),
                ),
              const Divider(),
              const SizedBox(height: Space.x3),
              GuideAvatar(
                size: AvatarSize.small,
                pose: GuidePose.delighted,
                line: story.quiz.isEmpty
                    ? 'Well read! That’s the whole story.'
                    : 'Well read! ${story.quiz.length} questions are waiting, if you’d like them.',
              ),
              const SizedBox(height: Space.x3),
              FilledButton(
                key: const Key('finish'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
                onPressed: () async {
                        if (_finishing) return;
                        _finishing = true; // a double tap must not stack two quizzes
                        final seen = _untapped(story);
                        Object? again;
                        try {
                          await learner.seenUntapped(seen);
                          await learner.finishStory(story.id, words: story.wordCount);
                          if (!context.mounted) return;
                          final opener = widget.quizOpener;
                          again = opener != null
                              ? await opener(context, story)
                              : await openQuiz(context, story, canContinue: widget.nextEpisodeId != null); // skips an empty quiz
                        } finally {
                          _finishing = false;
                        }
                        if (!context.mounted) return;
                        // "Back to library" and "Next story" leave the story; the library opens the next one.
                        if (again == false || again == QuizExit.library) Navigator.pop(context);
                        if (again == QuizExit.next || again == QuizExit.continueSeries) Navigator.pop(context, again);
                      },
                child: Text(story.quiz.isEmpty ? 'Back to library' : 'Take the quiz'),
              ),
              if (story.quiz.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    await learner.seenUntapped(_untapped(story));
                    await learner.finishStory(story.id, words: story.wordCount);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: const Text('Back to library'),
                ),
              // A series with a next episode: go straight on to it (the quiz result offers the same).
              if (widget.nextEpisodeId != null)
                OutlinedButton(
                  key: const Key('continue-series'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
                  onPressed: () async {
                    await learner.seenUntapped(_untapped(story));
                    await learner.finishStory(story.id, words: story.wordCount);
                    if (context.mounted) Navigator.pop(context, QuizExit.continueSeries);
                  },
                  child: const Text('Continue'),
                ),
            ]),
          ),
          ),
          ),
          ),
        );
      },
    );
  }
}

/// One paragraph. Flowing: all sentences run on in one block, each followed by a translate button, and the
/// English of revealed sentences appears under the paragraph. Otherwise one sentence per line, English under it.
/// Either way punctuation is kept with its word, so no line starts with a comma or full stop.
class _ParagraphView extends StatelessWidget {
  const _ParagraphView({
    required this.story,
    required this.sentences,
    required this.paragraphIndex,
    required this.learner,
    required this.audio,
    required this.revealed,
    required this.sentenceKey,
    required this.flowing,
    required this.onPlay,
    required this.onToggleEnglish,
    required this.onWord,
  });
  final Story story;
  final List<Sentence> sentences;
  final int paragraphIndex;
  final LearnerStore learner;
  final AudioBarController audio;
  final Set<String> revealed;
  final GlobalKey Function(String sentenceKey) sentenceKey;
  final bool flowing;
  final void Function(int s) onPlay, onToggleEnglish;
  /// A word tapped in sentence `s` of this paragraph.
  final void Function(Word, int s, Sentence) onWord;

  String _key(int s) => '$paragraphIndex:$s';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        if (!flowing) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var s = 0; s < sentences.length; s++)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.x1_5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: Space.wordSpace, runSpacing: Space.x1, children: _units(context, s)),
                  _english(context, s),
                ]),
              ),
          ]);
        }
        // The paragraph flows as one block, broken after each sentence whose English is open, so the
        // translation sits right under its own sentence and the paragraph carries on below it.
        final parts = <Widget>[];
        var start = 0;
        for (var s = 0; s < sentences.length; s++) {
          final open = revealed.contains(_key(s));
          if (!open && s < sentences.length - 1) continue;
          parts.add(Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Space.wordSpace,
            runSpacing: Space.x1,
            children: [for (var k = start; k <= s; k++) ..._units(context, k)],
          ));
          if (open) parts.add(_english(context, s));
          start = s + 1;
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: parts);
      },
    );
  }

  Widget _english(BuildContext context, int s) {
    final c = context.dc;
    final on = revealed.contains(_key(s));
    return AnimatedSize(
      duration: Motion.of(context, Motion.quick),
      child: on
          ? Padding(
              padding: const EdgeInsets.only(top: Space.x0_5, bottom: Space.x1),
              child: Text(sentences[s].en,
                  key: ValueKey('en-${_key(s)}'), style: TextStyle(color: c.inkMuted, fontStyle: FontStyle.italic)),
            )
          : const SizedBox(width: double.infinity),
    );
  }

  /// The sentence as unbreakable units (a word plus the punctuation that touches it), then its translate button.
  List<Widget> _units(BuildContext context, int s) {
    final c = context.dc;
    final sentence = sentences[s];
    final highlight = audio.activeSentence == _key(s) ? c.highlight.withValues(alpha: Tint.readAloud) : null;
    final groups = <List<Widget>>[
      for (final unit in unitsOf(sentence.tokens))
        [
          for (final tok in unit)
            if (story.resolve(tok) case final w?)
              WordView(word: w, genderColours: learner.genderColours, onTap: () => onWord(w, s, sentence))
            else
              PunctView(tok.w),
        ]
    ];
    final on = revealed.contains(_key(s));
    // excludeSemantics hides the InkWell's own actions, so the screen-reader actions are given here.
    final toggle = Semantics(
        button: true,
        label: on ? 'Hide English' : 'Show English',
        onTap: () => onToggleEnglish(s),
        onLongPressHint: 'read this sentence aloud',
        onLongPress: () => onPlay(s),
        excludeSemantics: true,
        child: InkWell(
          key: ValueKey('tr-${_key(s)}'),
          onTap: () => onToggleEnglish(s),
          onLongPress: () => onPlay(s),
          borderRadius: BorderRadius.circular(Radii.pill),
          child: Padding(
            // 48 dp wide, the minimum touch target; the height follows the line of text.
            padding: const EdgeInsets.symmetric(horizontal: (Sizes.touchTarget - Sizes.iconMd) / 2, vertical: Space.x2),
            child: Icon(Icons.translate,
                size: Sizes.iconMd, color: on ? c.accent : c.inkMuted),
          ),
        ),
      );
    // The translate button rides with the sentence's last word, so it never starts a line on its own.
    Widget unit(List<Widget> g) => Container(
          decoration:
              highlight == null ? null : BoxDecoration(color: highlight, borderRadius: BorderRadius.circular(Radii.xs)),
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: g),
        );
    // The sentence's first unit carries its key (read-aloud scrolls to it).
    final key = sentenceKey(_key(s));
    if (groups.isEmpty) return [KeyedSubtree(key: key, child: toggle)];
    final last = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [unit(groups.last), toggle]);
    return [
      for (var k = 0; k < groups.length - 1; k++) k == 0 ? KeyedSubtree(key: key, child: unit(groups[k])) : unit(groups[k]),
      groups.length == 1 ? KeyedSubtree(key: key, child: last) : last,
    ];
  }
}
