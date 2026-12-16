import copy

import pytest

from story_build import build_story, parse_source
from story_check import check_story

BASE_SENT = [
    "Der Hund geht heute. | The dog goes today.",
    "Das Kind sieht den Hund. | The child sees the dog.",
    "Der Mann fährt nach Haus. | The man drives home.",
]


def make_text(sentences=20, paras=4, level="A1", extra_header="", words_per=9, quiz=None, new=""):
    """A source that builds in the tiny lexicon and passes by default."""
    base = "Der Hund und das Kind sehen den Mann und das Haus heute"  # 12 words
    lines = ["id: t", "title: Test | Test", "level: " + level, "tags: a, b", extra_header, new]
    per = [sentences // paras + (1 if i < sentences % paras else 0) for i in range(paras)]
    for n in per:
        lines.append("#")
        for _ in range(n):
            lines.append("Der Hund und das Kind sehen den Mann{Mann} und das Haus. | The dog and the child see the man and the house.")
    lines.append(quiz or "quiz: Wer geht? | Who goes? | *Der Hund / Das Kind / Der Mann")
    return "\n".join(lines) + "\n"


@pytest.fixture
def story(lexicon):
    src = parse_source(make_text())
    s, errors = build_story(src, lexicon)
    assert not errors
    return s


def run(story, lexicon, **kw):
    return check_story(story, lexicon, library_dir=None, **kw)


def fails(story, lexicon, **kw):
    return " | ".join(run(story, lexicon, **kw).fails)


def test_a_good_story_passes(story, lexicon):
    rep = run(story, lexicon)
    assert not rep.fails, rep.fails
    assert "20 sentences" in rep.text()


def test_sentence_count_limits(lexicon):
    for n, bad in ((17, True), (18, False), (25, False), (26, True)):
        s, _ = build_story(parse_source(make_text(sentences=n)), lexicon)
        assert ("sentences (need 18 to 25)" in fails(s, lexicon)) == bad, n


def test_paragraph_count_limits(lexicon):
    for p, bad in ((2, True), (3, False), (5, False), (6, True)):
        s, _ = build_story(parse_source(make_text(paras=p)), lexicon)
        assert ("paragraphs (need 3 to 5)" in fails(s, lexicon)) == bad, p


def test_word_count_limits(story, lexicon):
    s = copy.deepcopy(story)
    s["paragraphs"] = [p[:1] for p in s["paragraphs"]] + s["paragraphs"][:1] * 14  # few words
    assert "German words" in fails(s, lexicon)
    long_story, _ = build_story(parse_source(make_text(sentences=23)), lexicon)
    assert "German words" not in fails(long_story, lexicon)  # 23 x 11 = 253 words is allowed
    s = copy.deepcopy(long_story)
    s["paragraphs"][0] = s["paragraphs"][0] * 3
    assert "German words" in fails(s, lexicon)


def test_de_must_equal_the_joined_tokens(story, lexicon):
    story["paragraphs"][0][0]["de"] = "Etwas anderes."
    assert "does not equal the joined tokens" in fails(story, lexicon)


def test_word_without_a_lemma_fails(story, lexicon):
    story["paragraphs"][0][0]["t"][0] = {"w": "Zeitung"}
    assert "word without a resolvable lemma" in fails(story, lexicon)
    story["paragraphs"][0][0]["t"][0] = {"w": "Der", "l": "nonexistent"}
    assert "unknown lemma" in fails(story, lexicon)


def test_quiz_must_have_three_options_and_a_valid_answer(story, lexicon):
    story["quiz"][0]["opts"] = ["a", "b"]
    assert "2 options (need 3)" in fails(story, lexicon)
    story["quiz"][0]["opts"] = ["Der Hund", "Das Kind", "Der Mann"]
    story["quiz"][0]["a"] = 3
    assert "answer index" in fails(story, lexicon)
    story["quiz"][0]["a"] = 2
    assert "quiz" not in fails(story, lexicon)


def test_em_dash_and_en_dash_fail_but_a_numeric_range_is_fine(story, lexicon):
    story["paragraphs"][0][0]["en"] = "The dog — the big one."
    assert "dash" in fails(story, lexicon)
    story["paragraphs"][0][0]["en"] = "The dog – the big one."
    assert "dash" in fails(story, lexicon)
    story["paragraphs"][0][0]["en"] = "The dog is 3–5 years old."
    assert "dash" not in fails(story, lexicon)


def test_straight_quotes_in_english_fail(story, lexicon):
    story["paragraphs"][0][0]["en"] = "He says \"hello\"."
    assert "straight quote" in fails(story, lexicon)
    story["paragraphs"][0][0]["en"] = "It isn't far."
    assert "straight quote" in fails(story, lexicon)
    story["paragraphs"][0][0]["en"] = "He says “hello”, it isn’t far."
    assert "straight quote" not in fails(story, lexicon)


def test_german_quotes_must_be_low_high(story, lexicon):
    s = story["paragraphs"][0][1]
    s["de"] = "Er sagt: “Hallo”."
    s["t"] = [{"w": s["de"]}]
    out = fails(story, lexicon)
    assert "closing “ with no opening" in out or "opening „" in out
    s["de"] = "Er sagt: \"Hallo\"."
    s["t"] = [{"w": s["de"]}]
    assert "German quotes" in fails(story, lexicon)


def test_us_spellings_fail(story, lexicon):
    for bad in ("The color is gray.", "The theater is in the center.", "My favorite meter.", "We are traveling."):
        story["paragraphs"][0][0]["en"] = bad
        assert "US spelling" in fails(story, lexicon), bad
    story["paragraphs"][0][0]["en"] = "The colour is grey in the centre."
    assert "US spelling" not in fails(story, lexicon)


def test_too_many_new_words_and_unused_new_words(lexicon):
    heads = ["Fähre", "Kabine", "Insel", "Hafen", "Welle"]
    new = "\n".join("new: %s = die | %sn | thing" % (h, h) for h in heads)
    s, errors = build_story(parse_source(make_text(new=new)), lexicon)
    out = fails(s, lexicon)
    assert "5 new words (at most 4)" in out
    assert "not used in the story" in out


def test_a1_story_with_a2_words_fails_and_lists_them(lexicon):
    text = make_text(level="A1").replace("Haus.", "Haus und Mal.", 1).replace(" The dog and the child see the man and the house.", " x.", 1)
    s, errors = build_story(parse_source(text), lexicon)
    assert not errors
    out = fails(s, lexicon)
    assert "A1 story uses A2 lexicon words: Mal" in out
    s["level"] = "A2"
    assert "A2 lexicon words" not in fails(s, lexicon)


def test_warnings_for_long_sentences_and_single_use_nouns(lexicon):
    text = make_text().replace("Der Hund und das Kind sehen den Mann{Mann} und das Haus.",
                               "Der Hund und das Kind sehen den Mann{Mann} und das Haus und der Tisch und das Kind und der Hund.", 1)
    s, _ = build_story(parse_source(text), lexicon)
    rep = run(s, lexicon)
    assert any("over 12 words" in w for w in rep.warns)
    assert any("used only once" in w and "Tisch" in w for w in rep.warns)


def test_duplicate_story_id(tmp_path, story, lexicon):
    import json
    (tmp_path / "other.json").write_text(json.dumps({"id": "t"}), encoding="utf-8")
    rep = check_story(story, lexicon, library_dir=tmp_path, path=tmp_path / "t.json")
    assert any("duplicate story id" in f for f in rep.fails)
    (tmp_path / "other.json").write_text(json.dumps({"id": "different"}), encoding="utf-8")
    rep = check_story(story, lexicon, library_dir=tmp_path, path=tmp_path / "t.json")
    assert not any("duplicate" in f for f in rep.fails)


def test_report_text_counts_levels_and_lists_new_words(lexicon):
    new = "new: Fähre = die | Fähren | ferry"
    text = make_text(new=new).replace("das Haus.", "die Fähre.", 1)
    s, errors = build_story(parse_source(text), lexicon)
    assert not errors
    rep = run(s, lexicon)
    t = rep.text()
    assert "word tokens by level:" in t and "A1" in t and "new words (1): Fähre = ferry" in t
