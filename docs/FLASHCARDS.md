# Flashcards: spec and build plan

Agreed with Conor on 8 Dec 2026. The app is for Conor only for now. Flashcards are a second function next to reading. This replaces the "Review (SRS)" sketch in SCOPE.md §3.7 where they differ.

## 1. What it does

- **Two decks:**
  - **Story words:** words Conor tapped while reading. Each card shows the sentence he met the word in.
  - **HSK 2 and HSK 3:** the full HSK 3.0 level 2 and 3 lists. Story words come first; HSK words fill the rest of each day's new cards.
  - A third source (his "Mandarin_vocabulary_HSK" Google Sheet) may come later. It is not in v1.
- **Card direction (v1):**
  - **Front:** the character(s), tone-coloured as in the reader.
  - **Back:**
    - pinyin with tone marks
    - a short English gloss
    - the story sentence with the word highlighted (story words only)
    - a play button for the word, and for the sentence, using the offline TTS already in the app
  - Meaning-to-character and listening cards are for later, not v1.
- **Rating:** Again, Good, Easy. Hard is left out to keep it simple; FSRS still works with three buttons.
- **"Know it":** shown on a card's first showing only. It removes the word from the deck for good, and marks it known in the passive word model.
- **Known (added 10 Dec 2026, decision 13 in docs/NEXT-PLAN.md):** a word is known when Conor tapped Know it (on a card or in the quick sort) or its card’s FSRS stability is 21 days or more (`FlashCard.counts`, `FlashcardStore.knownWords`). HSK 3 coverage is the share of the HSK 3.0 level 1 to 3 words that are known. Progress (a “Words” panel) and the library’s progress line show these; the reading model’s own count is no longer shown.
- **Reading time (added 10 Dec 2026, decision 12):** the reader counts time while it is open and in front, and stops counting after 2 minutes with no scroll or tap (`ReadingTimer`). Seconds are stored per local day (`LearnerStore.readingSeconds`, key `readingTime`); Progress shows minutes read this week. Earlier days have none.
- **Over the months and Your week (added 10 Dec 2026, decision 11):** each month keeps its last words-known and coverage figures (`LearnerStore.monthly`, saved whenever the library or Progress shows them, from this build on). Progress lists each month, newest first, with minutes read. On a Monday the library shows a closable “Your week” card: last week’s minutes, words known and HSK 3 coverage.

## 2. Pacing (agreed)

- **New cards:** 10 a day by default. A setting in Settings allows 5 to 20.
- **Scheduling:** FSRS with desired retention 0.9 and the default parameters.
- **Reviews:** no daily cap. After missed days, flashcard home shows the backlog calmly, for example "64 cards waiting, about 9 minutes", and lets Conor do part of it ("Do 20").
- **Tone:** no streaks, no red badges, no guilt. 东坡's lines stay kind and under about 10 English words (project rule).
- **Bursts beyond the day (added 10 Dec 2026, Conor’s request):** once today’s reviews and new cards are done, flashcard home and the end-of-session screen say “Done for today. Keep going?” with up to two buttons:
  - **“10 more new cards”:** the next new cards in the usual order (story words, then the HSK decks), past the day’s allowance. It can be tapped again and again. Extra cards count only on the day they’re started, so tomorrow keeps its full allowance (`FlashcardStore.extraNewCards`).
  - **“Practise ahead”:** started cards due in the next 3 days, soonest first, at most 20, answered and scheduled through FSRS as normal (`FlashcardStore.aheadCards`). Hidden when there are none.
  - With neither, the line stays “All done for today. New cards come tomorrow.”
- **Quick sort (added 10 Dec 2026, decisions 14 and 15 in docs/NEXT-PLAN.md):** a run of Know it / Not sure over every HSK 1 word and every HSK 2 or 3 word the reading model assumed known (`LearnerStore.knownWords`: a word read without a tap). Flashcard home shows a “Quick sort” panel while words are left, above Today.
  - **Know it** removes the word for good, as “Know it” on a card does, and marks it known in the reading model.
  - **Not sure** keeps it as a normal new card, in its deck’s usual order.
  - Neither starts the card, so the sort never uses the day’s new-card allowance. Each answer is saved at once (`FlashCard.sorted`), so it can be done in as many sittings as Conor likes (“Carry on sorting”).
  - Words already started, removed or sorted, and decks switched off, are left out (`FlashcardStore.sortCandidates`). A word with a Story words card is sorted through that card.
  - The card is the session card (front, tap to check the back), with the two buttons in the bottom third.

## 3. How it's built

### 3.1 Scheduler

- Use the Dart package `fsrs` 2.0.1 (MIT; repository open-spaced-repetition/dart-fsrs; min Dart SDK 3.3, which fits the app's `>=3.5.0`).
  - Its classes are `Scheduler`, `Card`, `ReviewLog`, `Rating` and `State`.
  - Review with `scheduler.reviewCard(card, Rating.good)`, which returns `(card, reviewLog)`.
  - Serialise with `toMap()` and `fromMap()`.
  - Times are UTC only.
- Use the default `Scheduler()` with `desiredRetention: 0.9`. Map the three buttons to `Rating.again`, `Rating.good` and `Rating.easy`.
- The publisher is unverified on pub.dev. Check the repository and pin the exact version before adding it.

### 3.2 Storage

- Progress today lives in `shared_preferences`, as JSON blobs (`LearnerStore`). That suits small settings, but review history grows with every answer.
- Store flashcards in their own JSON file in the app documents folder: `<documents>/flashcards.json`, holding cards (FSRS map, deck, word, source) and a capped review log. Follow the pattern of `file_personal_story_store.dart`, which already writes JSON files there.
  - Write it atomically: a temporary file, then a rename.
  - Keep the last 2,000 log rows. FSRS needs only the card state to schedule.
- Keep the "new cards a day" setting and the deck order in `LearnerStore` with the other settings.

### 3.3 Story words and their sentences

- Today `LearnerStore.tapped(word)` (called from `features/reader/reader_screen.dart` around lines 130 to 134) saves only the word. No story or sentence is kept.
- **From now on:** pass the story id and sentence index to the flashcard store on each tap. Keep the first sentence a word was met in, plus the latest.
- **Words tapped before this change:** on first run of flashcards, look for the word in the stories on the phone (bundled, cached and personal, via `LibraryRepository`), and use the first sentence that contains it. If none is found, the card shows no sentence.
- Glosses and pinyin for story words come from that story's `lex` entry, which matches the context.

### 3.4 HSK deck data

- `data/hsk/hsk30.csv` has the level, simplified and traditional forms, and pinyin, but no English. `data/lexicon.json` has levels and numbered pinyin, also with no English.
- **HSK 1 added (10 Dec 2026, decision 14 in `docs/NEXT-PLAN.md`):** the deck is now `app/assets/flashcards/hsk1-3.json`, HSK 3.0 levels 1 to 3 in list order (2,193 words, 134 KB), and HSK 1 is its own deck, before HSK 2. Level 1 glosses are in `data/flashcards/hsk1-glosses.json` (two Sonnet batches, all 497 read by the main model, 2 corrected). A level 1 word listed again later (等, 白, 会 and 21 more) now sits in HSK 1, with a gloss covering the level 1 sense first (等 “to wait; and so on”).
- Add a pipeline script, `pipeline/build_flashcard_deck.py`, that writes `app/assets/flashcards/hsk2-3.json` (now `hsk1-3.json`, above). For each HSK 3.0 level 2 and 3 word, it writes:
  - simplified and traditional forms
  - pinyin with tone marks (spoken form, as in `enrich`)
  - level
  - a short gloss, of 1 to 4 words
- **Glosses:**
  - Start from CC-CEDICT, via the existing `enrich` gloss helpers.
  - A Sonnet pass shortens and cleans them in batches. Never use per-character joined glosses (see the " + " bug in the story pipeline).
  - The main model spot-checks a sample of 50 before shipping.
- The output must be well under 1 MB. Don't bundle `complete.json` (9.4 MB).
- Add the CC-CEDICT attribution to the credits screen if it's not already there.
- Skip words the passive model already counts as known (`assumedKnown` or `probablyKnown`) when choosing new cards. Don't delete them from the deck. Once a word has been through the quick sort (§2), the passive model no longer hides it.

### 3.5 Screens

1. **Flashcard home:**
   - Today's count ("10 new · 23 due") and a Start button.
   - A calm backlog panel when needed.
   - Deck toggles: Story words, HSK 2, HSK 3.
2. **Card:** front, then a tap to show the back. The back has the rating buttons, plus "Know it" on a first showing.
3. **End of session:** cards done, time taken and one line from 东坡. A button back to reading.
4. **Settings:** new cards a day (5 to 20).
5. **Navigation:** a bottom bar with Reading and Flashcards. Reading keeps today's library as its home.

Use the design tokens in `app/lib/core/theme/` and the accessibility rules in `docs/DESIGN-SYSTEM.md`:
- 48 dp targets.
- Screen-reader labels; a card reads as "夜市, yè shì, night market".
- Reduced motion: no flip animation when it's set.

The visual style comes from the moodboard session's `docs/VISUAL-DIRECTION.md` once it's agreed.

## 4. Build order

Each step goes on its own `wip/flashcards-*` branch. Follow the repo `CLAUDE.md` and `docs/TESTING.md`: get a Sonnet review of the diff, push, wait for `scripts/ci-wait.sh`, check on the emulator, and merge only when Conor says so.

1. **Data** (doesn't depend on the redesign):
   - Add `fsrs` and build the flashcard store, with unit tests for scheduling, persistence and the daily new-card picker.
   - Record the story and sentence on each tap.
   - Backfill sentences for older taps.
2. **HSK deck:** the pipeline script, the asset, and a gloss spot-check report for Conor.
3. **Screens:** home, card, end of session and the setting. Built on the current tokens, restyled later if the new look lands after this.
4. **Navigation:** the bottom bar. Do this after the new look is agreed, because it changes every screen's frame.

## 5. Open questions (ask Conor when reached)

- Should a story word's card show the traditional form when Traditional mode is on? (Probably yes, following the reader's script setting.)
- Should cards he rates Again often show up as "tricky words" on the progress screen? (Later.)
