# Testing the app when Flutter can't run here

Smart App Control on the dev PC blocks Flutter's `dartvm.exe`, so `flutter test`, `flutter analyze` and `dart` can't run locally. GitHub Actions is the first place app code is compiled. Each widget test is written blind, so the checks below have to happen in your head and in a review before the push, not after.

## The working rule

1. App changes (`app/**`) go on a branch, for example `wip/<topic>`. Never push them straight to `main`.
2. Push the branch. The **Test** workflow (`.github/workflows/test.yml`) runs `flutter analyze` and `flutter test --reporter expanded`. It doesn't build the APK, so it's quicker than the main build.
3. Wait for the result with plain git (no `gh` CLI or API token needed). From a Claude session, run this in the background:
   ```bash
   scripts/ci-wait.sh wip/<topic>
   ```
   It prints `RESULT.txt`. When the result is red, it also prints the analyzer errors and warnings and the failing tests. Exit code 0 means green, and 1 means red.
   By hand: `git fetch origin ci-result/wip-<topic> && git show FETCH_HEAD:RESULT.txt` (the `/` in the branch name becomes `-`). Full logs are in `test.txt` and `analyze.txt` on the same ref.
4. If it's red, fix it on the branch and push again. A newer push cancels the run in progress.
5. Check the change on the emulator with an APK built from the branch. Once Test passes on that push, `build-apk.yml` runs and force-pushes the branch's APK to `apk-wip/<topic>` (replaced on each push; `BUILT_FROM.txt` names the commit). From a Claude session, run this in the background:
   ```bash
   scripts/apk-fetch.sh wip/<topic> <scratch>/deutsch.apk
   ```
   It waits until the APK for the pushed head is published (about 8 minutes after the push: Test, then the build), then writes it. Exit code 0 means written, and 3 means no APK in time. The APK build starts only after a green Test run and doesn't re-run the tests, so a red push gets no APK and the script ends with 3. A push that changes nothing under `app/` runs no Test and so builds no APK.
   By hand, in Git Bash (PowerShell's `>` corrupts binary files): `git fetch origin apk-wip/<topic> && git show FETCH_HEAD:deutsch.apk > deutsch.apk`.
   Install it on the `the` emulator (`adb install -r`), open the app and check the change. It installs over main's build, since both use the shared debug key.
6. Merge to `main` once the Test result is green and the emulator check has passed (`CLAUDE.md`; no need to ask Conor). Main then runs Test and, once it passes, `build-apk.yml`, which publishes the APK to the `apk` branch. Afterwards you can delete the branch's CI refs: `git push origin --delete apk-wip/<topic> ci-result/wip-<topic>`.

The analyzer gate fails on errors and warnings. Infos (style lints) are counted in `RESULT.txt` but don't fail it.

## Before every push: the checklist

Each item below comes from a real fix commit on main.

1. **Every `test` and `testWidgets` call is inside `main()`.** Check the closing brace after adding tests at the end of a file. (`96356e1`)
2. **Fixtures agree with the assertions.** Read the fixture itself, not your memory of it. If the test says "two missed questions", count the wrong answers the test actually taps against the fixture's answer keys. (`8811fe1`)
3. **Scroll before you tap.** The default test surface is 800x600, and phones are taller and narrower, so anything below the first screen isn't hit-testable. Use `tapVisible` (helpers), or `ensureVisible` or `scrollUntilVisible` first. Lazy lists don't even build far items, so `find` returns nothing until you scroll. (`c73449c`)
4. **Semantics values have the right type.** A progress indicator's `semanticsValue` must be numeric text (`'40'` or `'40%'`). Words such as "Question 2 of 5" go in `semanticsLabel`. Check what the test reads against what the widget sets. (`ffb7643`)
5. **Large text doesn't overflow.** Any new button, row or chip: pump it at `largeText` on `phoneSmall` and call `expectNoOverflow`. Rows of fixed-width children overflow first. Prefer `Wrap`, `Flexible` or `Expanded` with ellipsis. (`ffb7643`)
6. **Fake servers return realistic, distinct data.** Each call returns a new id and new content, as the real server would. A fake that returns the same lesson twice hid a double-save bug, and the real server never does that. Use `FakeServer` and its `call` counter. Check `server.unmatched` is empty, so the app didn't call a route the test didn't expect. Fake JSON must match `docs/SERVER-API.md` field names. (`e42cb77`)
7. **`pumpAndSettle` only settles finite animations.** A spinner (`CircularProgressIndicator`), a repeating animation or a periodic `Timer` makes it time out. Use `pump()` or `pump(duration)` there. Timers and delayed futures need fake time to pass: `await tester.pump(const Duration(seconds: 1))`. Real file or network I/O never completes in fake async: inject fakes. A test that ends with a pending timer fails with "A Timer is still pending".
8. **Localisation and script maps cover every new character.** Chinese UI text passed through `uiZh(...)` needs each simplified character that differs in traditional script in `uiTradChars`, and every character in `uiCheckedChars` (`app/lib/core/models/ui_script.dart`). Otherwise `ui_script_test.dart` fails, or the text shows half-converted. A new English string that a test finds by text must match exactly, including punctuation such as `·` and `…`. (`ffb7643`: 们 to 們)
9. **Asset caching between tests.** Asset loads are cached across tests, and a load started in one test's fake-async zone never completes in the next. Clear the bundle in `setUp(() => rootBundle.clear())` when tests load assets.
10. **JSON with Chinese text needs `charset=utf-8`.** `http.Response(body, 200)` encodes as Latin-1 and throws on Chinese. Use `jsonResponse(...)` from the helpers.
11. **Imports.** Import `package:material_ui/material_ui.dart`, not `flutter/material`. Check that every symbol used is imported, and that no import is left unused, since the analyzer flags it.

## Before every push: the review

After writing the code and tests, and before pushing, run a **fresh Sonnet subagent** (Agent tool, `model: "sonnet"`) as a reviewer. Give it:
- the diff: `git diff main...HEAD -- app/lib app/test` (plus any uncommitted changes),
- this file's checklist,
- the instruction to check each new or changed test against each item, reading the fixtures and widgets the test relies on (not just the test), and to list concrete problems with file and line, or say "none found".

Fix what it finds, then push the branch. The reviewer catches blind-authoring slips. CI is still the judge.

## Shared helpers (`app/test/helpers/`)

Import them with `import 'helpers/helpers.dart';`. Their own tests are in `app/test/helpers_test.dart`.

| Helper | What it removes |
|---|---|
| `pumpScreen(tester, home, prefs:, textScale:, size:, dark:, providers:, settle:)` | Set-up drift: mock preferences, `LearnerStore`, Dongpo theme, phone-sized surface and text scale in one call. Returns the learner store. |
| `phoneSmall`, `phoneTall`, `largeText` | Testing on the 800x600 default, which no phone has. |
| `expectNoOverflow(tester)` | Overflows at large text going unnoticed. |
| `tapVisible(tester, finder)` | Tapping a widget below the fold. It scrolls first, then taps and settles. |
| `FakeServer({...})` and `jsonResponse(...)` | Fakes that return identical data each call, silently answer unknown routes, or break on Chinese text. |

New tests should use them. Existing tests keep their own set-up unless they're being changed anyway.

## If you'd like faster feedback

Installing WSL would let `flutter test` run locally in about a minute, since Linux binaries inside WSL aren't subject to Smart App Control. That's Conor's choice to make. Don't install it unasked.

## Saving Actions minutes

GitHub Actions minutes are limited (they ran out on 9 Dec 2026). To keep use down:
- Push once per finished step, not after every commit; a newer push cancels the older run anyway.
- Fetch a branch APK only when you need the emulator check.
- Delete a branch's CI refs after merging (step 6).
- `build-apk.yml` is triggered by `workflow_run`, so GitHub always uses the copy on main; a change to it takes effect only once merged.
