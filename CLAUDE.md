# Deutsch reader: rules for every session

A German A1 to A2 graded reader, copied from Dongpo Reader (C:\dev\dongpo) and converted. Separate app (applicationId com.dongporeader.deutsch), separate repo (github.com/snousht/deutsch-reader). Never push to Dongpo's repo.

## App changes go through a branch

- Never push `app/**` changes straight to `main`. Work on `wip/<topic>` and push it.
- Wait for the Test workflow: `bash scripts/ci-wait.sh wip/<topic>` (run it in the background). It reads the result from the `ci-result/<branch>` ref with plain git.
- Pushing `app/**` to a `wip/<topic>` branch also builds a release APK once its Test run passes. Fetch it: `bash scripts/apk-fetch.sh wip/<topic> <scratch>/deutsch.apk` (Git Bash, not PowerShell, which corrupts the file). Install it on the emulator with adb (`/c/dev/android-sdk/platform-tools/adb.exe`). Main's APK is on the `apk` branch.
- Merge to main once the Test result is green and the change has been checked on the emulator from the branch's APK. No force-push to `main` or `apk`.
- Before pushing, follow `docs/TESTING.md`, including the fresh review of the diff.
- Flutter can't run on this PC (Smart App Control), so CI is the only compiler.

## Costs

GitHub Actions has a $5 monthly budget shared with Dongpo. Don't add workflows, triggers, matrix builds or heavier runners without asking Conor. Push once per finished step.

## Content

- Story format and lexicon contract: `docs/STORY-FORMAT.md`. The real lexicon is built in C:\dev\deutsch-data; copy its `lexicon.json` to `app/assets/lexicon/` and its decks to `app/assets/flashcards/` (`deck-a2.json` is bundled but not yet used). Never copy its `raw/` folder.
- Read-aloud: `scripts/make_audio.py app/assets/library/<id>.json` makes `app/assets/audio/<id>.mp3` with edge-tts (German neural voice) and writes the timings into the story.
- The guide is a grey cat in a blue hussar uniform: `app/assets/guide/portrait.webp` (600x800) and `avatar.webp` (512x512 face crop), made from `C:\dev\deutsch-data\portrait\portrait-original.jpg`. Its name, Baron von Purbus, lives in one constant, `guideName` in `app/lib/features/guide/guide_avatar.dart`.
- UI text: British English, typographic quotes and apostrophes, no em dashes. No Chinese anywhere in the app.
