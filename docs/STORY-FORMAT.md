# Story and lexicon format (v1)

Everything the app reads ships as assets in `app/assets/`. The app reads exactly what is described here; anything else in the files is ignored.

## Lexicon: `assets/lexicon/lexicon.json`

The word list, built in `C:\dev\deutsch-data` (1,480 A1 and A2 lemmas from Wiktionary via kaikki.org, levels from the Goethe-Institut lists; see its REPORT.md). Copy a new build over this file; the credits screen carries its attribution.

```json
{
  "version": 1,
  "sources": [{"name": "…", "licence": "…", "url": "…", "attribution": "…"}],
  "lemmas": {
    "U-Boot": {"head": "U-Boot", "art": "das", "pos": "noun", "plural": "U-Boote", "forms": null, "gloss": "submarine", "cefr": "A2"},
    "fahren": {"head": "fahren", "art": null, "pos": "verb", "plural": null, "forms": "fährt · fuhr · ist gefahren", "gloss": "to go, to travel", "cefr": "A1"}
  },
  "forms": {"fährt": ["fahren"], "U-Boote": ["U-Boot"]}
}
```

- **Lemma id** (the key): any string, unique. Stories, flashcards and the A1 deck refer to words by it. Use the head without article (`"fahren"`, `"U-Boot"`); homographs get `#` and a tag (`"Bank#1"`, `"See#2"`, `"sein#poss"`).
- `head`: the dictionary form without article.
- `art`: `"der"`, `"die"`, `"das"` or `null`. A non-null `art` makes the word a noun for gender colours.
- `pos`: `noun`, `verb`, `adj`, `adv`, `pron`, `prep`, `conj`, `det`, `num`, `particle`, `other` or `name`.
- `plural`: the plural without article (`"U-Boote"`), `"no plural"`, or `null` when it doesn't apply. The card shows "die U-Boote" in the plural colour, or "no plural".
- `forms`: one display line of verb (or adjective) forms, `"fährt · fuhr · ist gefahren"`. Shown under the head where Chinese showed pinyin.
- `gloss`: short English meaning.
- `cefr`: `"A1"`, `"A2"` or `null`. Shown as the stamp on the word card.
- `forms` (top level): every inflected form to the lemma ids it can belong to. Used for tokens without a lemma id and for quiz questions given as plain text. Looked up as written, then in lower case.

## A1 deck: `assets/flashcards/deck-a1.json`

A JSON array of lemma ids in teaching order: `["Guten Tag", "hallo", "danke", …]`. Ids missing from the lexicon, and names, are skipped.

## Library index: `assets/library/index.json`

```json
{"schema": 1, "stories": [{"id": "brot-unter-wasser", "title": {"de": "Brot unter Wasser", "en": "Bread under water"}, "level": "A2", "tags": ["food", "sea"], "sentences": 22}]}
```

Optional `series: {"id": "…", "part": 2}` links episodes ("Continue" after the quiz). Order in the file is newest first.

## Story: `assets/library/<id>.json`

```json
{
  "schema": 1,
  "id": "brot-unter-wasser",
  "version": 1,
  "title": {"de": "Brot unter Wasser", "en": "Bread under water"},
  "level": "A2",
  "tags": ["food", "sea", "history"],
  "lex": {
    "U-Boot": {"head": "U-Boot", "art": "das", "pos": "noun", "plural": "U-Boote", "gloss": "submarine", "cefr": null, "kind": "new"},
    "Tom": {"head": "Tom", "pos": "name", "gloss": "Tom, a name", "kind": "name"}
  },
  "paragraphs": [[
    {"de": "Heute fährt Tom mit dem Bus nach Laboe.", "en": "Today Tom takes the bus to Laboe.",
     "t": [{"w": "Heute", "l": "heute"}, {"w": " "}, {"w": "fährt", "l": "fahren"}, {"w": " "}, {"w": "Tom", "l": "Tom"}, {"w": " "},
           {"w": "mit", "l": "mit"}, {"w": " "}, {"w": "dem", "l": "der"}, {"w": " "}, {"w": "Bus", "l": "Bus"}, {"w": " "},
           {"w": "nach", "l": "nach"}, {"w": " "}, {"w": "Laboe", "l": "Laboe"}, {"w": "."}]}
  ]],
  "quiz": [
    {"de": "Woher kommt Tom?", "en": "Where does Tom come from?", "t": [ … ], "opts": ["Aus Kiel", "Aus London", "Aus Laboe"], "a": 1}
  ],
  "audio": {"url": "assets/audio/brot-unter-wasser.mp3", "voice": "de-DE-KatjaNeural", "timings": [[0, 2310], [2310, 5020]]}
}
```

- `level`: `"A1"` or `"A2"`.
- `lex`: the story's own words, which win over the app lexicon: new words (`"kind": "new"`, card says "New word", no stamp) and names (`"kind": "name"` or `"pos": "name"`; card says "Name", never makes a flashcard). Same fields as a lexicon lemma.
- Sentence: `de` (the German text; if missing, the tokens joined), `en` (the English translation: British spelling, typographic quotes and apostrophes, no em dashes) and `t` (tokens).
- Tokens, in order, joined they give the sentence exactly:
  - a word: `{"w": "fährt", "l": "fahren"}`. `w` is the surface form, `l` the lemma id (in `lex` or the app lexicon). Optional `g`: a gloss for this sentence when the lemma's doesn't fit (`"zum"` → "to the; zum ersten Mal = for the first time"). Optional `pl`: `true` for a plural noun (plural colour); when it is left out, a noun is plural when its form equals the lemma's plural or the plural plus "n".
  - a space: `{"w": " "}`. Spaces separate words; punctuation without a space before or after stays with its word on the line.
  - punctuation or a number: `{"w": "."}`, `{"w": "„"}`, `{"w": "67"}`. No `l`.
  - A word token without `l` is looked up through the lexicon's `forms`; if nothing matches it shows as plain, untappable text.
- Quiz: `de` (question), `en`, `opts` (three German answers, plain text), `a` (index of the right one), and optional `t` tokens (else the question is split into words and looked up through `forms`).
- `audio` (optional): written by `scripts/make_audio.py`. One `[startMs, endMs]` span per sentence, paragraphs flattened in reading order. Without it (or if the count doesn't match the sentences) the phone's German voice reads instead.

## Checks for a new story

Every word token's `l` exists in `lex` or the lexicon (a word the lexicon lacks goes in `lex` as `"kind": "new"`); levels are A1 or A2 apart from at most a few `"new"` words; `de` equals the joined tokens; the quiz answer index is 0 to 2. Then run `python scripts/make_audio.py app/assets/library/<id>.json` and add the story to `index.json`.
