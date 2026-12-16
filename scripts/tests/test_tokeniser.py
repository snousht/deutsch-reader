from story_build import tokenise, strip_hints, parse_hint, split_sentence


def kinds(text):
    return [(k, s) for k, s, _ in tokenise(text)]


def test_words_spaces_punctuation_join_back_to_the_sentence():
    text = "Lena fährt heute nach Oslo."
    toks = tokenise(text)
    assert "".join(t[1] for t in toks) == text
    assert toks[-1][:2] == ("punct", ".")
    assert [t[0] for t in toks[:3]] == ["word", "space", "word"]


def test_german_quotes_are_separate_punctuation_tokens():
    assert kinds("Sie sagt: „Hallo!“") == [
        ("word", "Sie"), ("space", " "), ("word", "sagt"), ("punct", ":"), ("space", " "),
        ("punct", "„"), ("word", "Hallo"), ("punct", "!"), ("punct", "“")]


def test_apostrophe_inside_a_word_stays_in_the_word_but_a_closing_one_does_not():
    assert kinds("Wie geht’s?") == [("word", "Wie"), ("space", " "), ("word", "geht’s"), ("punct", "?")]
    assert kinds("‚Ja’") == [("punct", "‚"), ("word", "Ja"), ("punct", "’")]


def test_hyphenated_compounds_are_one_word():
    assert kinds("das U-Boot") == [("word", "das"), ("space", " "), ("word", "U-Boot")]


def test_numbers_with_separators_are_single_tokens():
    assert kinds("Es kostet 3,50 Euro um 8:30 Uhr, 1.000 mal.") == [
        ("word", "Es"), ("space", " "), ("word", "kostet"), ("space", " "), ("num", "3,50"), ("space", " "),
        ("word", "Euro"), ("space", " "), ("word", "um"), ("space", " "), ("num", "8:30"), ("space", " "),
        ("word", "Uhr"), ("punct", ","), ("space", " "), ("num", "1.000"), ("space", " "), ("word", "mal"), ("punct", ".")]


def test_a_number_ending_a_sentence_keeps_its_full_stop_apart():
    assert kinds("Es sind 67.") == [("word", "Es"), ("space", " "), ("word", "sind"), ("space", " "), ("num", "67"), ("punct", ".")]


def test_runs_of_white_space_become_one_space_and_ends_are_trimmed():
    assert kinds("  Ja,   nein  ") == [("word", "Ja"), ("punct", ","), ("space", " "), ("word", "nein")]


def test_hints_are_removed_from_the_text_and_attached_to_the_word():
    toks = tokenise("Er liebt sein{sein#poss} Boot.")
    assert "".join(t[1] for t in toks) == "Er liebt sein Boot."
    hint = [t[2] for t in toks if t[1] == "sein"][0]
    assert hint.lemma == "sein#poss" and hint.gloss is None and hint.pl is None


def test_hint_with_gloss_keeps_equals_and_semicolons():
    h = parse_hint("zu|to the; zum ersten Mal = for the first time")
    assert h.lemma == "zu" and h.gloss == "to the; zum ersten Mal = for the first time"


def test_hint_flags_for_plural_and_singular():
    assert parse_hint("Meter|pl").pl is True
    assert parse_hint("|pl").lemma is None and parse_hint("|pl").pl is True
    assert parse_hint("Meter|sg").pl is False
    h = parse_hint("Meter|pl|metres")
    assert h.pl is True and h.gloss == "metres"


def test_strip_hints():
    assert strip_hints("zum{zu|to the} Meer, 67 Meter{Meter|pl}.") == "zum Meer, 67 Meter."


def test_split_sentence_ignores_bars_inside_hints():
    de, en = split_sentence("Er geht zum{zu|to the} Meer. | He goes to the sea.", 1)
    assert de == "Er geht zum{zu|to the} Meer." and en == "He goes to the sea."
