import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))

import pytest


def lemma(head, pos, cefr="A1", art=None, plural=None, gloss=None, forms=None):
    return {"head": head, "art": art, "pos": pos, "plural": plural, "forms": forms,
            "gloss": gloss or head, "cefr": cefr}


@pytest.fixture
def lexicon():
    """A tiny lexicon in the real file's shape."""
    lemmas = {
        "der": lemma("der", "det"), "das": lemma("das", "pron", "A2"), "ein": lemma("ein", "det"),
        "er": lemma("er", "pron"), "es": lemma("es", "pron"), "sie": lemma("sie", "pron"), "Sie": lemma("Sie", "pron"),
        "sein": lemma("sein", "verb", "A2"), "sein#poss": lemma("sein", "det"),
        "ihr": lemma("ihr", "pron"), "ihr#poss": lemma("ihr", "det"),
        "an": lemma("an", "prep"), "zu": lemma("zu", "prep"), "in": lemma("in", "prep"), "mit": lemma("mit", "prep"),
        "fahren": lemma("fahren", "verb", forms="fährt · fuhr · ist gefahren"),
        "sehen": lemma("sehen", "verb"), "aussehen": lemma("aussehen", "verb"), "ansehen": lemma("ansehen", "verb"),
        "ziehen": None, "wer": lemma("wer", "pron"), "zwei": lemma("zwei", "num"), "haben": lemma("haben", "verb"),
        "anziehen": lemma("anziehen", "verb", "A2"), "umziehen": lemma("umziehen", "verb"),
        "Bank#1": lemma("Bank", "noun", art="die", plural="Bänke", gloss="bench"),
        "Bank#2": lemma("Bank", "noun", "A2", art="die", plural="Banken", gloss="bank"),
        "Meter": lemma("Meter", "noun", art="der", plural="Meter"),
        "Mann": lemma("Mann", "noun", art="der", plural="Männer"),
        "Haus": lemma("Haus", "noun", art="das", plural="Häuser"),
        "Kind": lemma("Kind", "noun", art="das", plural="Kinder"),
        "Hund": lemma("Hund", "noun", art="der", plural="Hunde"),
        "Tisch": lemma("Tisch", "noun", art="der", plural="Tische"),
        "alt": lemma("alt", "adj"), "klein": lemma("klein", "adj"),
        "heute": lemma("heute", "adv"), "und": lemma("und", "conj"), "nicht": lemma("nicht", "particle"),
        "Mal": lemma("Mal", "noun", "A2", art="das", plural="Male"),
        "erste": lemma("erste", "adj", "A2"),
        "gehen": lemma("gehen", "verb"), "wissen": lemma("wissen", "verb"), "weiß": lemma("weiß", "adj"),
        "Eis": lemma("Eis", "noun", "A2", art="das"), "Ei": lemma("Ei", "noun", art="das", plural="Eier"),
    }
    lemmas = {k: v for k, v in lemmas.items() if v}
    forms = {
        "der": ["der", "das"], "die": ["der", "das"], "das": ["der", "das"], "dem": ["der", "das"], "den": ["der", "das"],
        "sie": ["sie", "Sie"], "ihnen": ["sie", "Sie"], "ihm": ["er", "es"], "sein": ["sein#poss", "sein"],
        "seine": ["sein#poss"], "seiner": ["er", "es", "sein#poss"], "ist": ["sein"], "war": ["sein"], "sind": ["sein"],
        "ihr": ["ihr", "sie", "ihr#poss"],
        "am": ["an"], "zum": ["zu"], "im": ["in"],
        "fährt": ["fahren"], "fuhr": ["fahren"], "gefahren": ["fahren"],
        "sieht": ["aussehen", "ansehen", "sehen"], "sehen": ["aussehen", "ansehen", "sehen"],
        "zieht": ["anziehen", "umziehen"],
        "Bank": ["Bank#1", "Bank#2"], "Häuser": ["Haus"], "Männer": ["Mann"], "Kinder": ["Kind"],
        "Hunde": ["Hund"], "Tische": ["Tisch"], "altes": ["alt"], "alte": ["alt"], "kleine": ["klein"],
        "geht": ["gehen"], "gehe": ["gehen"], "weiß": ["wissen", "weiß"], "Eis": ["Ei", "Eis"],
        "eine": ["ein"], "haben": ["haben"], "erste": ["erste"], "ersten": ["erste"],
    }
    return {"version": 1, "lemmas": lemmas, "forms": forms}
