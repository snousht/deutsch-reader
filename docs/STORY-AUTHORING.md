# Writing a story

Writers do not write the app JSON. They write one text file, `stories-src/<id>.txt`; `scripts/story_build.py` turns it into `app/assets/library/<id>.json` (format: `STORY-FORMAT.md`), updates `library/index.json`, runs the checker and makes the audio.

Python on this PC: `C:\Users\conor\AppData\Local\Python\pythoncore-3.15-64\python.exe`, always run with `-I`.

```
python -I scripts/story_build.py stories-src/<id>.txt            # check, write JSON and index, make audio
python -I scripts/story_build.py stories-src/<id>.txt --no-audio # same without audio (fast, offline)
python -I scripts/story_build.py stories-src/<id>.txt --redo-audio
python -I scripts/story_check.py <id | path to library json>     # check only
python -I -m pytest scripts/tests -q                             # the tools' own tests
```

If any word cannot be resolved or any check FAILs, nothing is written. Fix the source and run again. Audio is only remade when the sentences changed (or with `--redo-audio`); it needs the network.

## Source format

```
id: die-nachtfaehre
title: Die Nachtfähre | The night ferry
level: A2
tags: travel, sea, food
series: nachtfaehre | 2
new: Fähre = die | Fähren | ferry
new: abfahren = verb | fährt ab · fuhr ab · ist abgefahren | to depart
name: Lena = Lena, a name

#
Lena fährt heute nach Oslo. | Lena is going to Oslo today.
Sie hat eine kleine Kabine. | She has a small cabin.
#
Die Fähre fährt um acht ab. | The ferry leaves at eight.
quiz: Wohin fährt Lena? | Where is Lena going? | Nach Kiel / *Nach Oslo / Nach Berlin
```

- Header lines: `id` (lower case letters, digits, hyphens; the file name must be `<id>.txt`), `title` (`German | English`), `level` (`A1` or `A2`), `tags` (comma list), optional `series: <series id> | <part number>`.
- `#` on a line of its own starts a paragraph. One sentence per line, `German | English` (spaces round the bar). A blank line, or a line starting `//`, is ignored.
- `quiz:` lines come after the text: `German question | English question | option / option / option`, with `*` in front of the right option. Always three options. The question is tokenised like a sentence (hints work); options are plain text.
- `name: Head = gloss` for a person or place. It never makes a flashcard. A name also matches with a genitive s (`Lenas`).
- `new: Lemma = art | plural | gloss` for a noun (`art` is der, die or das; plural can be `no plural`). For anything else: `new: Lemma = pos | forms | gloss` where `pos` is verb, adj, adv, prep, conj, det, num, pron, particle or other, and `forms` is the display line (`fährt · fuhr · ist gefahren`, or empty). A new word must not already be in the lexicon.
  A new word matches its head, its plural (+n for the dative), the usual -s/-es/-n/-en endings, the forms on its `forms` line, regular verb endings (-e -st -t -en -te -ten -et, ge-…-t, zu-infinitive) and adjective endings. Anything else: add a hint.
- English: British spelling, typographic quotes and apostrophes (’ “ ”), no dashes used as dashes. German: quotes are „ “, apostrophes ’, no dashes.

## Hints

A hint is `{...}` straight after a German word. It is removed from the text.

| Hint | Meaning |
|---|---|
| `sein{sein#poss}` | use this lemma id |
| `zum{zu\|to the; zum ersten Mal = for the first time}` | lemma plus a sentence gloss (`g` in the JSON) |
| `Meter{\|pl}` or `Meter{Meter\|pl}` | plural noun (`pl: true`) |
| `Meter{\|sg}` | singular (`pl: false`) |
| `Meter{Meter\|pl\|metres}` | lemma, flag and gloss together |

Use a hint when the tool stops with "several possible lemmas" or "no lemma found" for an inflected form, when you want a different lemma than the preference below, or to give a sentence-specific gloss.

## How a word gets its lemma

In this order; the first rule that fits wins.

1. The hint, if it names a lemma.
2. The story's own `new:` and `name:` words (and their forms, see above).
3. The preference table (function words, below).
4. The contraction table (below). These also set the gloss.
5. A lexicon lemma id equal to the word.
6. The lexicon `forms` map, exact.
7. Lower case (sentence-initial capitals): lemma id, then `forms`.
8. A word with an apostrophe (`geht’s`) is tried again without the part after it.

When step 6 or 7 gives several lemmas: if they are all verbs and one is the plain verb that the others end with (`sehen` among `aussehen`, `ansehen`, `fernsehen`), that one is used. A split-off separable verb such as "sieht ... aus" then needs a hint (`sieht{aussehen}`). Any other case, and any word with no candidate, stops the build with an error that gives the line, the sentence, the word and the candidates (id, part of speech, level, gloss). Nothing is guessed for content words.

### Preference table (function words)

Always the same answer, so a story does not depend on list order. A hint overrides every row.

| Word | Lemma |
|---|---|
| der, die, das, den, dem, des, derer, deren, denen | `der` (the determiner; for the pronoun write `das{das\|that}`) |
| sie | `sie`; capital `Sie` or `Ihnen` away from the start of a sentence or quotation is the formal `Sie`; `Sie` at the start is `sie` |
| ihm | `er` |
| ihnen | `sie` |
| seiner, ihrer, meiner, deiner, euer, unser | `sein#poss`, `ihr#poss`, `mein`, `dein`, `euer`, `unser` |
| wessen | `wer` |
| wart, gewesen | `sein` |
| weiß | `wissen` (for the colour write `weiß{weiß}`) |
| sein, ihr | possessive (`sein#poss`, `ihr#poss`) when the next word is capitalised, a number, or an adjective; the verb or pronoun when the next word is punctuation, a verb, preposition, conjunction, article, pronoun or adverb; anything unclear stops with an error and a hint suggestion |

### Contractions

| Word | Lemma | Gloss |
|---|---|---|
| am | an | at the, by the, on the |
| ans | an | to the, onto the |
| aufs | auf | onto the, on the |
| beim | bei | at the, by the; beim + verb = while doing |
| durchs | durch | through the |
| fürs | für | for the |
| im | in | in the |
| ins | in | into the |
| übers | über | over the, about the |
| ums | um | around the |
| vom | von | from the, of the |
| zum, zur | zu | to the |

### Plural flag

`pl: true` is set when a noun's form equals its plural (or plural + n) and differs from the head. A noun whose plural equals its singular (Meter, Fischbrötchen) is plural only after a number or a quantity word (zwei … zehn, viele, alle, einige, mehrere, wenige); otherwise it gets `pl: false`. Use `{|pl}` or `{|sg}` to override.

## Tokens

Each sentence becomes word, space and punctuation or number tokens; joined, they equal the German text. Each opening „ and closing “ is its own token. A hyphenated word (U-Boot) is one word. Numbers with `.` `,` `:` inside (3,50 / 1.000 / 8:30) are one number. Runs of spaces become one space.

## The checker

FAIL (build stops, exit code 1):

- a word without a resolvable lemma; German text not equal to the joined tokens
- a quiz question without three options, or an answer index outside them
- an em dash or en dash used as a dash (an en dash between digits is fine), or a spaced hyphen as a dash
- straight quotes or apostrophes in English (use ’ “ ”); straight or wrong quotes in German; unclosed „
- sentences outside 18 to 25; paragraphs outside 3 to 5; German words outside 150 to 260
- more than 4 new words; a new word that is not used, or that is already in the lexicon
- an A1 story that uses A2 lexicon words (listed)
- a duplicate story id, or a file name that is not the id
- US spellings from a short list (color, center, meter, theater, favorite, traveling, gray, neighbor, harbor, flavor, honor, organize, realize)

WARN (reported, build continues): sentences over 12 words; nouns used only once (recycle key words); more than 4 names or an unused name; quiz option words that are not in the lexicon.

The report ends with counts by level, the new words and the names.

## Order

`stories-src/ORDER.txt` lists story ids, one per line, newest first. That is the order in `library/index.json`. A new story is added at the top if it is missing. Existing index entries for stories that have no line in ORDER.txt keep their place after the listed ones.

## Files

`scripts/story_build.py` (parser, tokeniser, resolver, files), `scripts/story_check.py` (checker), `scripts/make_audio.py` (audio), tests in `scripts/tests/`. The Python files change nothing in `app/lib`, and the Test workflow only runs for changes under `app/`, so a story that changes `app/assets/` triggers one Test run when pushed.
