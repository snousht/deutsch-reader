# Dongpo Reader visual direction: hand-off

Agreed with Conor on 8 Dec 2026. A later build session implements this. It maps every agreed choice onto the existing tokens in `app/lib/core/theme/` (see `docs/DESIGN-SYSTEM.md`) and lists the new components and assets.

- Moodboard: https://claude.ai/artifact/C8HFwWSxvc6MoDhZ5tS5pA (source `docs/visual-reference/moodboard.html`)
- Screen mockups, approved: https://claude.ai/artifact/XUfKEx15Fe92sz77i3SRNd (source `docs/visual-reference/mockups.html`; use the **Inkstone black** setting)
- Reference photos: `docs/visual-reference/` (terracotta figurine, Song portrait on silk, two calligraphy scrolls, three photos of Conor's dog, first Gemini portrait)

Note: the moodboard still shows the first, browner palette. The mockups (Inkstone black) and this document are the source of truth.

## 1. The direction in one paragraph

"Warm study (书房)": a Song scholar's study at night. Near-black inkstone backgrounds, cream text, cinnabar red for the seal and main buttons, silk gold for small accents and jade for right answers. Fraunces for English titles, Source Sans 3 for other English text, the system font for Chinese. Flat (no texture, no decorative drawings). 东坡 is Conor's own dog in a white Song court robe, painted as a Song silk portrait, and always still. Mood words: **lamplit, scholarly, kind, ink**.

Conor uses dark mode only. Dark is the designed mode; light must still work and pass AA (project rule) but was not mocked up.

## 2. Decisions

| # | Decision | Agreed |
|---|---|---|
| 1 | Overall feel | Warm study, made darker: inkstone black, not brown |
| 2 | Background black | Inkstone (#0E0D0C), chosen over a blue-black |
| 3 | Brand red | Cinnabar #B8432E for the seal and filled buttons |
| 4 | Button and link text | Cream ink everywhere; no pink, no red text |
| 5 | Fonts | Fraunces Light (titles; changed from SemiBold on 8 Dec 2026), Source Sans 3 (Latin body and UI), system font for Chinese and pinyin |
| 6 | Texture and illustration | Flat: colour only |
| 7 | 东坡 | Conor's dog (black brindle Staffordshire bull terrier type: broad head, folded rose ears, grey muzzle, white chest blaze) in a white Song court robe with a red sash, paws in folded sleeves, painted gongbi-style on silk. No court hat |
| 8 | 东坡 motion | None. A still image; blinking was rejected as "creepy" |
| 9 | Motion | One: jade ink spreading from the tap point on a right quiz answer. Plain 200 ms fades between screens |
| 10 | Tone colours | Unchanged, still protected. Brand colours never colour Chinese story text |
| 11 | Screens that matter most | Reader, then library, then quiz result |
| 12 | Keep from today | Big calm Chinese text, tap pinyin, word sheet layout, red seal as mark and fallback, flat outlined cards, tone colours |
| 13 | Navigation | Bottom tab bar: Reading and Flashcards. Progress stays as the line in the library header |
| 14 | Flashcard card | Dark surface with a gold edge; the answer fades in under the front (no 3D flip) |
| 15 | Rating buttons | Again and Easy outlined, Good filled cinnabar; none red. "Know it" only on a word's first showing |
| 16 | 东坡 in flashcards | Only at the end of a session (and on the welcome-back panel on flashcard home) |

## 3. Colour tokens (`colors.dart`)

### DongpoColors.dark (the designed mode)

| Role | Now | New | Contrast (on page #0E0D0C unless stated) | Notes |
|---|---|---|---|---|
| `page` | #111922 | **#0E0D0C** | | Inkstone black |
| `surface` | #1A2430 | **#181715** | | Cards, quiz options, flashcards, panels |
| `surfaceRaised` (new) | none | **#22201E** | | Sheets, menus, popups. Fixes the known gap: Material's seed tint on sheets and cards. Map `ColorScheme.surfaceContainer*` to `surface` / `surfaceRaised` |
| `bar` (new) | none | **#141312** | | Bottom tab bar background |
| `ink` | #ECEFE9 | **#ECE7DF** | 15.8 | Body text and every button label |
| `inkMuted` | #9AA8A1 | **#A8A097** | 7.5 (6.3 on raised) | English under Chinese, helper text. Also stops the current clash with the neutral tone colour (#9AA8A1) |
| `primary` | #C4432B | **#B8432E** | edge 3.6 | Seal, filled buttons, FAB |
| `onPrimary` | #FFF4E6 | **#FBEFE0** | 4.8 on primary | |
| `primaryText` | #FF8A73 | **#ECE7DF** (= ink) | 15.8 | Text and outlined buttons are cream. Theme already routes `textButtonTheme` and `outlinedButtonTheme` through this role |
| `accent` | #62C4A3 | **#D4B262** | 9.6 | Silk gold: level tags, progress bars, Continue reading edge, flashcard edge, section labels in Settings, tab indicator |
| `success` | #62C4A3 | **#86C7A4** | 9.9 | Jade: right answers, "Saved", read status |
| `attention` | #FF8A73 | **#B8432E** | edge 3.6 (3.3 on surface) | Now an edge colour only (meets 3:1 for non-text). Never used for text |
| `highlight` | #F2B83D | **#E8AC54** | used as a tint | Lamp glow behind the read-aloud sentence and the tapped word |
| `divider` | #2B3846 | **#2A2724** | decorative | |
| `outline` | #66788A | **#6F675E** | 3.5 (3.2 on surface) | Control edges, at least 3:1 |

### Tints (`metrics.dart`, `Tint`)

| Token | Now | New | Check |
|---|---|---|---|
| `readAloud` | .22 | **.16** | Weakest tone colour on the glow: 5.8:1 |
| `selectedWord` | .25 | **.12** | Weakest tone colour: 6.3:1 |
| `successFill` | .14 | **.12** | Weakest tone colour on jade-tinted surface: 5.6:1 |
| `attentionFill` | .12 | **0** | A wrong answer gets an edge and a cross, no fill |

At the old strengths, tone 1 and the neutral tone fell to about 4.2:1 on the tints. Keep these values or lower.

### DongpoColors.light (proposal, not mocked up)

Conor doesn't use light mode. These values keep the same roles on warm paper, and each passes AA. Check them on the emulator before shipping.

| Role | New light | Contrast on page |
|---|---|---|
| `page` | #F8F3EA | |
| `surface` / `surfaceRaised` | #FFFAF2 / #FFFFFF | |
| `bar` | #F1EBDF | |
| `ink` | #241C15 | 14.9 |
| `inkMuted` | #665849 | 6.2 |
| `primary` / `onPrimary` | #B3301D / #FFF6EA (unchanged) | 5.8 on primary |
| `primaryText` | #241C15 (= ink) | |
| `accent` | #80611A | 5.2 |
| `success` | #2E7352 | 5.2 |
| `attention` | #B3301D, edge only | |
| `highlight` | #F6C24A (unchanged) | used as a tint |
| `divider` | #E5DCCD | decorative |
| `outline` | #8A7966 | 3.7 |

The light tone colours (unchanged) all pass on #F8F3EA; the weakest, neutral #66706B, is 4.6:1.

### Rules to keep

- Tone colours (`ToneColours`) are unchanged in both modes. The existing test that no role equals a tone colour must still pass.
- Cinnabar, gold and jade never colour Chinese story text. Only tone colours (or ink, when tone colours are off) colour characters.
- No red text anywhere. Wrong answers: cinnabar edge plus a cross icon plus the words "Your answer".

## 4. Type (`type.dart`, `theme.dart`)

- Bundle **Fraunces** (Light, weight 300 only; Conor changed it from SemiBold on 8 Dec 2026) and **Source Sans 3** (400 and 600) in `app/assets/fonts/`, both from Google Fonts under the SIL Open Font License; include each licence file and list them in `pubspec.yaml` under `fonts:`. Add them to the Credits screen.
- `theme.dart`: set Source Sans 3 as the Latin UI family through `textTheme` (body, label, title small) and Fraunces Light (300) for `displayMedium`, `headlineSmall`, `titleLarge` and `titleMedium`.
- Chinese stays on the system font. Do not set a family on any Chinese style. Flutter falls back per glyph, so Chinese inside a Source Sans `Text` still renders in Noto Sans CJK; check this on the emulator, including Chinese punctuation (，。！？) and pinyin tone marks (ǎ ǚ), which Source Sans 3 covers.
- The `score` token (quiz result "3 / 3") becomes Fraunces Light (300) 56. Because the existing test forbids a family on `DongpoType` styles, move the score to `textTheme.displayMedium` (Fraunces) and narrow that test to Chinese styles only, or leave `score` in `DongpoType` and give it Fraunces with a documented exception. Recommended: move it to the text theme.
- `tag`: 12 to **13** (level and status labels on cards).
- `banner`: retire with the vertical title banner (already gone in the library-archive work); remove `Sizes.banner` once nothing uses it.

| Use | Style |
|---|---|
| App bar title (English) | Fraunces Light (300), 20 |
| App bar title (Chinese, e.g. 东坡书房, story title) | System font 600, 20 |
| Section headings (Continue reading, Library, Decks) | Fraunces Light (300), 18 |
| Panel headings (This week, Today) | Fraunces Light (300), 17 |
| Body, buttons, settings rows | Source Sans 3, 16 (600 for buttons) |
| Helper text, English under Chinese | Source Sans 3, 14, `inkMuted` |
| Labels and tags | Source Sans 3, 13 |
| Quiz score, big stats | Fraunces Light (300) (56 score; 24 to 28 stats) |
| Chinese: reader 24, question 26, sheet word 44, flashcard word 72 (56 once answered) | System font |

## 5. Shape, spacing, motion (`metrics.dart`)

- Keep the 4 dp grid, 48 dp touch targets and `buttonTall` 52. Buttons are fully round (`Radii.pill`).
- New radii: `Radii.sheet` = 22 (top corners of bottom sheets), `Radii.card` = 20 (flashcard), `Radii.fab` = 16. Cards, quiz options and panels stay `lg` 14.
- Elevation stays flat. Shadows only on the 坡 seal or 东坡 avatar, the FAB, sheets and menus.
- New: `Motion.inkSpread` = 600 ms, `Curves.easeOut`: a jade circle (success at 28% alpha, clipped to the option) grows from the tap point on the right answer. Under reduced motion it appears at once.
- Screen changes: `Motion.standard` 200 ms fade.
- Remove any plan for idle animation of 东坡 (the Rive plan in SCOPE.md §3.6 is replaced by still images).

## 6. Components, screen by screen

Measurements are from the mockups at 360 dp wide.

### Bottom tab bar (new)
Material `NavigationBar`, 64 dp, background `bar`, 1 dp `divider` line on top. Two destinations: Reading (book icon) and Flashcards (cards icon). Selected: indicator pill in `accent` at 22%, label `ink` 600; unselected: `inkMuted`. Shown on Library, Progress and Flashcard home; hidden in the reader, quiz and a flashcard session. The New story FAB sits above it.

### Library
- App bar: 东坡书房 (system font), sort and settings icons in `inkMuted`.
- Greeting row: 东坡 avatar 44 dp, his line in two parts (Chinese 16, English 14).
- Progress line: "2 of 4 stories this week · 312 words known ›", 13, `inkMuted`, opens Progress.
- Continue reading card: `surface`, 1 dp edge in `accent` (the only gold-edged card).
- Story cards: `surface`, `outline` edge, radius 14. Chinese title 20, English 14 muted, then a meta row: level in `accent`, status in `inkMuted` or `success` ("Read · Quiz 3/3"). ⋮ button 44 dp at the right.
- ⋮ menu: `surfaceRaised`, radius 12, 48 dp rows with icons: Archive, Delete. Delete keeps its confirm dialog.
- FAB "New story": `primary`, radius 16, 52 dp.

### Reader with word sheet
- Story text 24, tone colours on. Pinyin row reserved above words (11, `inkMuted`).
- Tapped word: `highlight` at `selectedWord` tint, radius 6, plus a 2 dp `accent` underline; its pinyin shows above it.
- Read-aloud sentence: `highlight` at `readAloud` tint, radius 8.
- Translate icon (文A) in `inkMuted`, 48 dp target.
- Word sheet: `surfaceRaised`, top radius 22, grab handle in `outline`. Word 44 in tone colours, pinyin 20 in tone colours, a 48 dp round play button with an `outline` edge, gloss 17, level label as plain text 13 ("Above your level · HSK 7"), divider, the story sentence (Chinese 16 ink, English 14 muted), then two outlined buttons: Ask 东坡 and Save.

### Quiz and result
- Progress: 4 dp bar in `accent` on `divider`, plus "Question 1 of 3" (13, muted).
- Question 26 in tone colours, English 14 muted underneath.
- Options: 56 dp, radius 14, `surface`, 1.5 dp `outline` edge. Right: `success` edge, `success` fill at `successFill`, tick and "Right" in `success`. Wrong: `attention` edge, no fill, cross and "Your answer" in `inkMuted`.
- Result: 东坡 avatar 56, score "3 / 3" in Fraunces 56 `ink` (not green), "3 of 3 correct" 14 muted, 东坡's line in a `surface` panel, review rows with ticks in `success`. Filled button follows the score (Next story when high, Read again when low); the other is outlined.

### Progress
`surface` panels, radius 14: This week (four 30 dp circles, filled `accent` for stories read); Days read (7-column calendar, read days `accent` at about 70% on `surfaceRaised`, today outlined in `ink`); stats row (stories read, words known, quiz average; Fraunces 24 numbers); Flashcards panel (words learned, due today, remembered %). No streak anywhere.

### Settings
Section labels in `accent` 15/600 (Reading, Read aloud, Flashcards). Rows 52 dp with `divider` lines. Text size as a four-part segmented control (selected segment `accent` at 22%). Switches: track `accent`. New: "New cards a day", a 5 to 20 slider (default 10) and "Story words first".

### Flashcard home
- Today panel: `surface`, 1 dp `accent` edge, radius 16: "Today", three figures (new, reviews, minutes) in Fraunces 28, then Start (filled).
- Decks list: Story words (tapped words, tagged "First" in `accent`), HSK 2, HSK 3. Each row: name 16/600, count line 13 muted, 4 dp progress bar in `accent`.
- After missed days, the Today panel becomes a welcome-back panel: 东坡 avatar 44 with 好久不见 and "Welcome back. The cards kept your place.", "86 reviews are waiting", "About 20 minutes in all. Do as much as suits you; new cards wait until reviews are done.", buttons Do 10 minutes (filled) and Do all 86 (outlined).

### Flashcard session
- Header: close (×), "3 of 34" in 15 muted, 4 dp `accent` progress bar.
- Card: `surface`, 1.5 dp edge in `accent` at 70%, radius 20. Top row: source ("Story word") left, "New" in `accent` right. Word 72 in tone colours, centred.
- Front: Show answer (filled, at the bottom) and "Or tap the card".
- Back: the word shrinks to 56 and the answer fades in below it (`Motion.standard`): pinyin 22 in tone colours with a play button, gloss 17, the story sentence (17, word marked with the lamp glow and a gold underline), "From 台北的夜市" 13 muted.
- Rating row: three equal buttons, 60 dp, radius 14: Again (outlined), Good (filled `primary`), Easy (outlined), each with its next interval in 12 muted. "Know it: don't show again" sits above as an underlined text button, only on a word's first showing.

### End of session
东坡 avatar 72, his line in a `surface` panel (今天学得很好。 "Ten new words, and the tea is still warm."), stats panel (new words, reviewed, minutes), "See again soon" with the words you missed in tone colours, then Back to reading (filled) and Done (outlined).

## 7. 东坡 assets

All in `app/assets/dongpo/`, still images (WebP), decorative (excluded from screen readers; his line next to him is read). The red 坡 seal stays as the fallback whenever an image is missing.

| Asset | Size | Use |
|---|---|---|
| `portrait.webp` | 1200 × 1600 (600 × 800 for now) | Full figure on silk with pale plum-blossom branches, tone on tone. Onboarding hero |
| `avatar.webp` | 512 × 512 | Head and shoulders, cropped from the portrait. Shown in a circle with a 2 dp `accent` ring at 44, 48, 56, 72 and 88 dp |
| `bow.webp`, `reading.webp`, `thinking.webp`, `writing.webp`, `delighted.webp`, `sleeping.webp` | 512 × 512 | The six poses (SCOPE.md §3.6), same style and crop as the avatar |

How they're made: Conor generates them in Gemini from `docs/visual-reference/gemini-prompt.txt` with the three dog photos attached.

Status on 8 Dec 2026: the portrait is done (`docs/visual-reference/dongpo-portrait-v2.jpeg`, 864 × 1152: stylised face, pale plum-blossom branches on silk). For now every slot uses crops of it:
- `docs/visual-reference/dongpo-avatar.webp` (512 × 512, head and shoulders, crop x 195 to 615, y 130 to 550 of the original). Checked at 44, 56, 72 and 88 dp on #0E0D0C in a circle with the gold ring: the face and ears read at 44 dp. The plum-blossom background stays in the crop; it is pale enough not to compete.
- `docs/visual-reference/dongpo-portrait.webp` (600 × 800) for the onboarding hero.
- The six poses fall back to the avatar crop until Conor makes pose images. A higher-resolution export from Gemini (at least 1200 × 1600) would give a sharper hero.

Copy the two WebP files into `app/assets/dongpo/` as `avatar.webp` and `portrait.webp` in the build.

## 8. Other assets and files to touch

- `app/assets/fonts/`: Fraunces and Source Sans 3 TTFs and their OFL licence files.
- Icons: Material Symbols (outlined) for the tab bar (book, cards), archive, delete, play, close; no new icon set needed.
- `docs/DESIGN-SYSTEM.md`: update the colour table, type section, radii, motion and 东坡 slots to match this document once built.
- `docs/SCOPE.md` §3.6: art is now still images of Conor's dog, not Rive animations.
- App icon (chosen by Conor on 9 Dec 2026, option A, no glow, original brush weight): the plum blossom from the background of `dongpo-portrait-v2.jpeg` (top-right crop, faded 35% towards silk #ECE2CC), with 东坡 stacked in cinnabar #B8432E. It's an adaptive icon (`mipmap-anydpi-v26`, foreground and background layers at 108 dp, characters inside the 66 dp safe zone) with legacy square and round PNGs for every density. Rebuild with `scripts/make_app_icon.py`. The characters use Ma Shan Zheng (SIL Open Font License 1.1, from github.com/google/fonts/tree/main/ofl/mashanzheng). The icon contains only rendered glyphs, and the font file isn't kept in the repo.

## 9. Screen changes the token pass can't cover

The design-system rule is that a brand pass touches only `core/theme/` and `app/assets/`. These need screen edits, so add the token first and then use it:

1. `quiz_screen.dart` (around line 257): wrong answers use `attention` for the edge only; the label and icon use `inkMuted`.
2. `quiz_screen.dart`: the ink-spread animation on the right answer (`Motion.inkSpread`).
3. Library: Continue reading card edge in `accent`; tag text size 13.
4. Reader: the tapped word's 2 dp `accent` underline.
5. Bottom tab bar and all flashcard screens (new; the flashcards build owns them).
6. `DongpoAvatar`: load the pose image in a circle with the gold ring; seal as fallback; no animation.

## 10. Still open

- 东坡 pose images (Conor, in Gemini); the avatar crop stands in until then.
- Light mode values above are a proposal; check on the emulator.
- If the look still feels warm or retro once built, try a deeper, less orange seal red (for example #A8322D); Conor kept #B8432E for now.
- Verify Fraunces and Source Sans 3 render well on Android at system font scale 2.0.
