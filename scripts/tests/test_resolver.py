import pytest

from story_build import Resolver, ResolveError, Hint, parse_hint, build_story, parse_source, StoryError


def res(lexicon, word, **kw):
    return Resolver(lexicon, kw.pop("story", None)).resolve(word, **kw)


def test_lexicon_id_equal_to_the_word(lexicon):
    assert res(lexicon, "Haus") == ("Haus", None)


def test_forms_map_exact(lexicon):
    assert res(lexicon, "fährt") == ("fahren", None)


def test_sentence_initial_capital_falls_back_to_lower_case(lexicon):
    assert res(lexicon, "Heute", first=True) == ("heute", None)
    assert res(lexicon, "Geht", first=True) == ("gehen", None)


def test_hint_wins_and_must_exist(lexicon):
    assert res(lexicon, "Bank", hint=parse_hint("Bank#2")) == ("Bank#2", None)
    with pytest.raises(ResolveError, match="no such lemma"):
        res(lexicon, "Haus", hint=parse_hint("Nope"))


def test_story_entries_come_before_the_lexicon(lexicon):
    story = {"Fähre": {"head": "Fähre", "art": "die", "pos": "noun", "plural": "Fähren", "forms": None, "gloss": "ferry", "cefr": None, "kind": "new"}}
    assert res(lexicon, "Fähre", story=story)[0] == "Fähre"
    assert res(lexicon, "Fähren", story=story)[0] == "Fähre"


def test_story_verb_forms_from_the_forms_line(lexicon):
    story = {"abfahren": {"head": "abfahren", "art": None, "pos": "verb", "plural": None,
                          "forms": "fährt ab · fuhr ab · ist abgefahren", "gloss": "to depart", "cefr": None, "kind": "new"}}
    for w in ("abfahren", "fährt", "fuhr", "abgefahren"):
        assert res(lexicon, w, story=story)[0] == "abfahren", w
    assert res(lexicon, "fahren", story=story)[0] == "abfahren"  # base of the separable verb


def test_names_with_genitive_s(lexicon):
    story = {"Lena": {"head": "Lena", "art": None, "pos": "name", "plural": None, "forms": None, "gloss": "Lena", "cefr": None, "kind": "name"}}
    assert res(lexicon, "Lenas", story=story)[0] == "Lena"


# --- preference table --------------------------------------------------------------------------

@pytest.mark.parametrize("w", ["der", "die", "das", "dem", "den", "Die"])
def test_articles_resolve_to_the_determiner(lexicon, w):
    assert res(lexicon, w, first=True)[0] == "der"


def test_hint_turns_das_into_the_pronoun(lexicon):
    assert res(lexicon, "das", hint=parse_hint("das|that"))[0] == "das"


def test_sie_is_she_at_the_start_and_formal_you_in_the_middle(lexicon):
    assert res(lexicon, "Sie", first=True)[0] == "sie"
    assert res(lexicon, "Sie", first=False)[0] == "Sie"
    assert res(lexicon, "sie")[0] == "sie"
    assert res(lexicon, "ihnen")[0] == "sie"


def test_sein_possessive_before_a_capitalised_noun(lexicon):
    assert res(lexicon, "sein", nxt=("word", "Haus"))[0] == "sein#poss"


def test_sein_possessive_before_an_adjective_and_verb_at_the_end(lexicon):
    assert res(lexicon, "sein", nxt=("word", "altes"))[0] == "sein#poss"
    assert res(lexicon, "sein", nxt=("end", None))[0] == "sein"
    assert res(lexicon, "sein", nxt=("word", "und"))[0] == "sein"


def test_sein_before_something_unclear_is_an_error_with_advice(lexicon):
    with pytest.raises(ResolveError) as e:
        res(lexicon, "sein", nxt=("word", "xyz"))
    assert "sein#poss" in str(e.value) and "hint" in str(e.value)


def test_ihr_follows_the_same_rule(lexicon):
    assert res(lexicon, "ihr", nxt=("word", "Kind"))[0] == "ihr#poss"
    assert res(lexicon, "ihr", nxt=("end", None))[0] == "ihr"


def test_genitive_forms_prefer_the_possessive(lexicon):
    assert res(lexicon, "seiner")[0] == "sein#poss"
    assert res(lexicon, "ihm")[0] == "er"


def test_wissen_not_white(lexicon):
    assert res(lexicon, "weiß")[0] == "wissen"
    assert res(lexicon, "weiß", hint=parse_hint("weiß"))[0] == "weiß"


# --- contractions ------------------------------------------------------------------------------

@pytest.mark.parametrize("w,lemma,gloss", [("am", "an", "at the"), ("Zum", "zu", "to the"), ("im", "in", "in the")])
def test_contractions_get_a_lemma_and_a_gloss(lexicon, w, lemma, gloss):
    lid, g = res(lexicon, w, first=True)
    assert lid == lemma and gloss in g


def test_hint_gloss_overrides_the_contraction_gloss(lexicon):
    from story_build import build_sentence
    errors = []
    s = build_sentence(Resolver(lexicon, {}), "Er ist zum{zu|to the; zum ersten Mal = for the first time} ersten Mal da", "x", 1, errors)
    zum = [t for t in s["t"] if t["w"] == "zum"][0]
    assert zum["g"].startswith("to the; zum ersten")


# --- several candidates and none ---------------------------------------------------------------

def test_plain_verb_beats_separable_compounds(lexicon):
    assert res(lexicon, "sieht")[0] == "sehen"


def test_content_word_with_several_candidates_is_an_error_listing_them(lexicon):
    with pytest.raises(ResolveError) as e:
        res(lexicon, "Bank")
    msg = str(e.value)
    assert "Bank#1" in msg and "Bank#2" in msg and "bench" in msg and "hint" in msg


def test_compound_verbs_without_a_plain_base_are_an_error(lexicon):
    with pytest.raises(ResolveError) as e:
        res(lexicon, "zieht")
    assert "anziehen" in str(e.value) and "umziehen" in str(e.value)


def test_exact_lemma_id_beats_the_other_candidates(lexicon):
    assert res(lexicon, "Eis")[0] == "Eis"


def test_unknown_word_is_an_error_telling_the_writer_what_to_add(lexicon):
    with pytest.raises(ResolveError) as e:
        res(lexicon, "Fähre")
    assert "new:" in str(e.value) and "Fähre" in str(e.value)


def test_build_reports_every_unresolved_word_with_its_sentence_and_line(lexicon):
    src = parse_source("id: x\ntitle: A | B\nlevel: A1\n#\nDer Hund sieht eine Fähre. | The dog sees a ferry.\nDie Bank ist alt. | The bench is old.\n")
    story, errors = build_story(src, lexicon)
    assert len(errors) == 2
    assert errors[0].startswith('line 5: "Der Hund sieht eine Fähre."') and "Fähre" in errors[0]
    assert "Bank" in errors[1] and errors[1].startswith("line 6")


def test_new_word_that_is_already_in_the_lexicon_is_refused(lexicon):
    src = parse_source("id: x\ntitle: A | B\nlevel: A1\nnew: Haus = das | Häuser | house\n#\nDas Haus. | The house.\n")
    with pytest.raises(StoryError, match="already in the lexicon"):
        build_story(src, lexicon)


# --- tokens, plural flags ----------------------------------------------------------------------

def test_plural_flags(lexicon):
    from story_build import build_sentence
    r = Resolver(lexicon, {})
    errors = []
    s = build_sentence(r, "Die Männer haben 67 Meter und ein Haus.", "x", 1, errors)
    toks = {t["w"]: t for t in s["t"] if "l" in t}
    assert toks["Männer"]["pl"] is True
    assert toks["Meter"]["pl"] is True      # after a number: plural
    assert toks["Haus"].get("pl") is None
    s2 = build_sentence(r, "Das ist ein Meter{Meter|sg} und zwei Meter.", "x", 1, errors)
    m = [t for t in s2["t"] if t["w"] == "Meter"]
    assert m[0]["pl"] is False and m[1]["pl"] is True
    assert not errors
