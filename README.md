# Deutsch (working name)

A German graded reader for Android, for an English-speaking learner at A1 to A2. A copy of the Dongpo Reader app with German inside: tap any word in a story to open its card (article, plural or verb forms, meaning, CEFR level), nouns coloured by gender, read-aloud, FSRS flashcards and a progress page. Works fully offline; stories ship with the app.

## Layout

```
app/                Flutter app (Android)
  lib/core/           models (story, lexicon), data (library, learner, flashcards), theme
  lib/features/       onboarding, library, reader, quiz, flashcards, progress, settings, guide
  assets/library/     bundled stories (index.json + <id>.json)
  assets/lexicon/     lexicon.json (the word list; docs/STORY-FORMAT.md)
  assets/flashcards/  deck-a1.json (lemma ids)
  assets/audio/       read-aloud mp3 per story, made on the PC (scripts/make_audio.py)
  assets/guide/       portrait.webp (600x800) and avatar.webp (512x512 face crop): the guide, a cat in a hussar uniform
docs/               STORY-FORMAT.md, TESTING.md, design system
scripts/            ci-wait.sh, apk-fetch.sh, make_audio.py
```

Workflow rules: CLAUDE.md. Testing without local Flutter: docs/TESTING.md.
