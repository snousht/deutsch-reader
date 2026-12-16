# Dongpo UI decisions (approved by Conor, 9 Dec 2026)

From the visual-direction session. These supersede the earlier parts of `docs/VISUAL-DIRECTION.md` (on branches wip/visual-direction and wip/visual-build) where they differ.

## Approved mockups
- All screens: https://claude.ai/artifact/1i2Dv1osbCfckJrE9pvLm4 (source `C:\dev\dongpo\docs\visual-reference\screens-v4.html`). Approved except the stamp, which is replaced by the one below.
- HSK stamp: https://claude.ai/artifact/EKDGy7VD1ExDV4gNTn7rLB (source `docs/visual-reference/stamp-d.html`). Approved.
- Source files in `docs/visual-reference/` are uncommitted on the main checkout (screens-v4.html, stamp-d.html, stamp-options.html, library-options.html, ui-options.html).

## What changed and what didn't
1. Keep the current app's screens, layouts and flows. Only the look of the graphics changes. The layout-options exploration (Tonight / Book / 东坡's study / Words) was rejected.
2. Colours as agreed earlier: Inkstone black (page #0E0D0C), cream ink #ECE7DF, muted #A8A097, cinnabar #B8432E for filled buttons, silk gold accents, jade #86C7A4 for right answers. No red text.
3. Headings: Fraunces Light (300). Already built on wip/visual-build.
4. **No tone colours in the design.** Conor doesn't use them: Chinese is plain cream everywhere. Keep the Settings toggle (shown off).
5. **Square corners everywhere:** panels, buttons, the FAB, sheets, menus, switches, checkboxes, calendar cells. Only round things stay round: the 东坡 avatar and the play button.
6. **Flat colour panels, no outlines.** Panels: list rows #1A1816; raised panels (Continue reading, word sheet, Today, flashcard) #232019; controls inside raised panels #2C2820. Panels separated by small gaps, not borders.
7. **Gilded accents** using a gold-leaf gradient (#9C7A32 → #E9CF85 → #C29A45 → #F2DC9A → #A9873C): a 4 dp left edge on Continue reading; a 3 dp top edge on the Today panel and flashcards; progress bars; the 东坡 avatar ring; thin rules after section headings (45% opacity); the selected tab marker; switch tracks when on; ticked checkboxes.
8. **Library is a list**, with no picture or icon per story. Each row: Chinese title, English title and status on the left; HSK stamp to the right; ⋮ menu after it.
9. **Stories and Flashcards switch with a two-tab bottom bar** (Stories, Flashcards; a short gold bar over the current tab). Shown on both home screens, hidden while reading, in a quiz or studying cards.
10. **Choosing flashcards:** Flashcard home lists the decks (Story words, HSK 2, HSK 3), each with a square tick box. Ticked decks feed the daily cards; › opens a deck to study it alone or browse its words with their status.
11. Quiz: right answer is a jade-tinted flat panel with a tick; wrong answer is a 4 dp cinnabar left edge plus a cross, no red text.
12. Reader: tapped word gets a 2 dp gold underline, a faint lamp glow (#E8AC54 at 14%) and its pinyin above. Read-aloud sentence gets the glow.

## HSK stamp (final)
- An upright seal: a solid red block with the level characters cut out (白文), so the panel colour shows through. No texture.
- Characters: the level number then 级, stacked (一级, 二级, 三级 …), Noto Serif SC weight 900 (carved serif look).
- Colour: seal red **#C9503A**. That's 4.0:1 against list rows and 3.6:1 against raised panels; passes as large, heavy text.
- Geometry, in a 62 × 112 box: red block inset 2, corner radius 12% of the width; characters 42 units, centred at y 31 and y 81 (dominant-baseline central), so the red margin is about 8 units on every side and between the characters. On the phone it's about 33 × 60 dp.
- For the build: centre each character by its ink, not its font box, so the margins look even. Measured ink in Noto Serif SC 900 per 100 units: 二 ascent 77 / descent −6; 一 55 / −38; 三 84 / −1; 级 86 / 10; all about full width.
- Accessibility: decorative, with the row's semantics label saying "HSK 2". Uses: library rows, the word sheet (word level), the HSK deck rows and the deck page header.
- Needs Noto Serif SC 900 bundled, subset to 一二三四五六级 (plus any higher levels needed), or the stamp drawn from SVG paths.

## Still to decide or do
- Merge order: wip/visual-direction (docs) and wip/visual-build (the skin). The build session should apply items 4 to 12 and the stamp on top of the skin already built.
- 东坡 pose images (Conor, in Gemini).
