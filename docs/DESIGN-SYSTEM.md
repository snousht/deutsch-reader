# Dongpo Reader design system

The brief a brand designer starts from. It describes the tokens every screen uses, the slots for illustration, and the rules a brand pass must keep. Written 15 Nov 2026 (UI/UX phase, step 2).

## The one rule

A brand pass changes only `app/lib/core/theme/` and `app/assets/`. No screen in `app/lib/features/` holds a colour, size, radius, duration or font of its own; each one reads a token. If a brand change seems to need a screen edit, a token is missing: add it to `core/theme/` first.

## Where the tokens live

| File | What | How screens read it |
|---|---|---|
| `colors.dart` | Colour roles (`DongpoColors`) and tone colours (`ToneColours`), light and dark | `context.dc.primary`, `context.tones.tone(3)` |
| `type.dart` | Chinese and app-specific type styles (`DongpoType`) | `context.type.readerZh` |
| `metrics.dart` | Spacing, radii, sizes, avatar sizes, motion, elevation, tints | `Space.x4`, `Radii.lg`, `Motion.quick` |
| `theme.dart` | Builds Material `ThemeData` from the tokens | `DongpoTheme.light()` / `.dark()` |

Colours and type are `ThemeExtension`s, so they change with light and dark mode and blend smoothly when the mode switches. Spacing, radii, sizes and motion are constants, so widgets can stay `const`.

## Colour roles

Named by job, not hue, so a brand can remap them.

| Role | Used for | Light | Dark |
|---|---|---|---|
| `page` | Screen background | #F8F3EA | #0E0D0C (inkstone) |
| `surface` | Cards, quiz options, panels, 东坡's line | #FFFAF2 | #181715 |
| `surfaceRaised` | Bottom sheets, menus, dialogs, popups | #FFFFFF | #22201E |
| `bar` | The bottom tab bar | #F1EBDF | #141312 |
| `ink` | Body text and every button label | #241C15 | #ECE7DF |
| `inkMuted` | English under Chinese, helper text, pinyin above words, a wrong answer's mark | #665849 | #A8A097 |
| `primary` / `onPrimary` | Filled buttons, the FAB, 东坡's seal (cinnabar) | #B3301D / #FFF6EA | #B8432E / #FBEFE0 |
| `primaryText` | Text and outlined buttons: cream ink, the same as `ink` (no red text) | #241C15 | #ECE7DF |
| `accent` | Silk gold: level labels, progress bars, the Continue reading edge, Settings section labels, the tab indicator, 东坡's ring | #80611A | #D4B262 |
| `success` | Jade: right answers, "Saved", read status | #2E7352 | #86C7A4 |
| `attention` | The edge of a wrong answer. An edge only, never text | #B3301D | #B8432E |
| `highlight` | Lamp glow (a tint): the sentence read aloud, the tapped word | #F6C24A | #E8AC54 |
| `divider` | Lines between content | #E5DCCD | #2A2724 |
| `outline` | The edge of a control (cards, quiz options, chips), at least 3:1 | #8A7966 | #6F675E |

Material's surface containers (`surfaceContainer*`) map to `surface` and `surfaceRaised`, and the surface tint is off, so the seed colour never tints a card or sheet. Dark is the designed mode (Conor reads in dark); light is the agreed proposal, checked on the emulator.

Every pair of text and background must reach WCAG AA (4.5:1, or 3:1 for text 18 pt and up) in both modes. Brand colours (cinnabar, gold, jade) never colour Chinese story text; only tone colours (or ink, with tone colours off) do.

Known gap (light mode only): the neutral tone (#66706B) is 4.6:1 on the light page, so on any tint (lamp glow, tapped word) it drops to about 4.3:1. Reader text at 24 and up counts as large text (3:1), so it passes there, but not at the Small reader size. Dark mode passes at 5.6:1 or more on every tint.

## Tone colours are protected

The five tone colours (`ToneColours`) are content, not brand. They tell the learner which tone a syllable has, the same way in every screen.

- They live apart from the colour roles, in their own extension.
- A brand palette never reuses them for anything else, and never overrides them. A test fails if a role colour equals a tone colour.
- Changing them is a learning decision, not a styling one: each must still pass AA for small text on `page` and `surface`, and the five must stay easy to tell apart, including for colour-blind readers.
- Tones never rely on colour alone. Pinyin tone marks carry the same information.

| Tone | Light | Dark |
|---|---|---|
| 1 (high) | #C0392B | #FF7A66 |
| 2 (rising) | #9A5B00 | #FFB547 |
| 3 (dipping) | #1F7A57 | #5FD3A4 |
| 4 (falling) | #2F55B5 | #86A8FF |
| neutral | #66706B | #9AA8A1 |

## Type

- **Chinese uses the system font stack** (Noto Sans CJK on Android, PingFang on iOS). This is a project rule. No `DongpoType` style sets a font family, and a test checks it. Chinese inside a Latin-styled `Text` falls back per glyph to the system font.
- **Latin fonts** (bundled in `app/assets/fonts/` with their SIL OFL licences, credited on the Credits screen): **Fraunces Light (300)** for `displayMedium` (the quiz score, 56), `headlineSmall` (24), `titleLarge` (app bar, 20) and `titleMedium` (section headings, 18); **Source Sans 3** (400, 600 for buttons) for everything else. Names in `BrandFonts`; set in `theme.dart` only.
- Every size follows the learner's system text size, because Flutter's `Text` applies it. Nothing may set a fixed text scale.

| Token | Size / height | Where |
|---|---|---|
| `readerZh` | 24 / 1.35 | Story text |
| `readerPinyin` | 11 / 1.1 | Pinyin above a word |
| `questionZh` | 26 / 1.5 | Quiz question |
| `sheetZh` | 44, semibold | The word in the word sheet |
| `glossZh` / `glossPinyin` | 20 / 15 | Quiz gloss popup |
| `option` | 18 / 1.3 | Quiz answers |
| `sheetPinyin` | 20 | The word sheet's pinyin (tone-coloured) |
| `sentenceZh` | 16 / 1.5 | A story sentence quoted in the word sheet |
| `tag` | 13 | Level and status labels on library cards |
| `seal` | bold | The 坡 glyph (half the seal's width) |

Latin UI text (titles, body, labels, buttons) uses the Material text theme.

The reader text size setting (Settings, Text size) has four steps, S M L XL: Chinese 20 / 24 / 28 / 34 and pinyin 11 / 11 / 13 / 15 (`DongpoType.readerSizes`). It applies to story text only, on top of the system text size, via `DongpoTheme.withReaderSize`.

## Spacing, radii, sizes

- **Spacing** is a 4 dp grid: `Space.x1` = 4, `x2` = 8, `x4` = 16, `x6` = 24, `x8` = 32. Half steps (`x1_5` = 6, `x2_5` = 10, `x3_5` = 14) exist because the current layout uses them. A brand pass may fold them into whole steps. `clearFab`, `clearAudioBar` and `clearBottomButton` keep the last item clear of floating controls.
- **Radii:** `xs` 4, `sm` 6 (tapped word), `md` 12 (menus), `lg` 14 (cards, quiz options, panels), `fab` 16, `card` 20 (flashcard), `sheet` 22 (top corners of sheets), `pill` (buttons are fully round).
- **Sizes:** the touch target is 48 dp minimum; `buttonTall` is 52 (full-width primary buttons); `option` 56 (quiz options); `tabBar` 64.
- **Elevation:** cards are flat with an outline. Only 东坡 (image or seal), the FAB, sheets and menus cast a shadow.

## Motion

`Motion.quick` (180 ms, small reveals), `standard` (200 ms, swapping views and the fade between screens), `scroll` (350 ms, following read-aloud), and `ease`.

The app has one animation: `Motion.inkSpread` (600 ms, ease-out), jade ink (`success` at `Tint.inkSpread`, 28%) spreading from the tap point across the right quiz answer when the learner picks it, then settling into the option's fill. Screens change with a plain fade (`FadePageTransitionsBuilder`).

When the system asks for reduced motion, movement is skipped: use `Motion.of(context, d)` for durations and `Motion.reduced(context)` to jump instead of scroll. 东坡 must hold still too.

## Illustration slots: 东坡

`DongpoAvatar` is the only place 东坡 appears.

- **Poses:** `bow`, `reading`, `thinking`, `writing`, `delighted`, `sleeping` (SCOPE.md §3.6). Every screen already asks for the right pose.
- **Sizes** (`AvatarSize`):

| Size | dp | Where |
|---|---|---|
| `inline` | 44 | Library and New story greetings |
| `small` | 48 | End of story |
| `medium` | 56 | Ask 东坡, quiz result |
| `large` | 72 | Waiting and error screens |
| `hero` | 88 | The largest circle (and the seal fallback for the portrait) |

- **Art:** still images in `app/assets/dongpo/`: `avatar.webp` (512, head and shoulders) shown in a circle with a 2 dp `accent` ring, and `portrait.webp` (the onboarding hero, `DongpoPortrait`). Every pose uses the avatar until pose images are painted; `dongpoAsset(pose)` is the one place to point a pose at its own file.
- **Fallback:** the red 坡 seal (`DongpoSeal`) whenever an image can't load.
- **His line:** `DongpoLine` shows a line that opens in Chinese and goes on in English as two parts, Chinese above, English smaller and muted below; in a `surface` panel, or plain beside him (the library greeting).
- **Decorative:** the art carries no information, so it is hidden from screen readers. 东坡's line next to him is read.
- **Motion:** none. 东坡 is always still.

## Rules a brand must keep

- Reading comes first. Nothing animates, pulses or badges inside a story.
- Never guilt. No red badges, countdowns or loss framing. `attention` marks a wrong answer, never the learner.
- Tone colours are protected (above).
- Chinese stays on the system font stack.
- AA contrast in both modes. Controls get 48 dp targets. Everything works at system font scale 2.0 and with TalkBack.
- Honest affordances: if it looks tappable, it does something; labels look like labels.
