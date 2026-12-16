"""Check a story's app JSON against the authoring rules (docs/STORY-AUTHORING.md).

    python scripts/story_check.py <story id | path to library json> [--lexicon path]

Prints a short report and exits 1 on any FAIL (0 otherwise). story_build.py runs the same check
before it writes anything.
"""
import json
import pathlib
import re
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
LEXICON_PATH = ROOT / "app" / "assets" / "lexicon" / "lexicon.json"
LIBRARY_DIR = ROOT / "app" / "assets" / "library"

SENTENCES = (18, 25)
PARAGRAPHS = (3, 5)
WORDS = (150, 260)
MAX_NEW = 4
LONG_SENTENCE = 12
MAX_NAMES = 4
MAX_A2_IN_A1 = 5

US_SPELLINGS = re.compile(
    r"\b(colou?rs?|colou?red|centers?|centered|meters?|theaters?|favorites?|traveling|traveled|travelers?|"
    r"gray|neighbors?|harbors?|flavors?|honor|organize[sd]?|realize[sd]?)\b", re.I)
US_OK = re.compile(r"\bcolour", re.I)  # British spellings that the pattern above also matches loosely


class Report:
    def __init__(self, story_id, level):
        self.id, self.level = story_id, level
        self.fails, self.warns, self.info = [], [], []

    def fail(self, msg):
        self.fails.append(msg)

    def warn(self, msg):
        self.warns.append(msg)

    def text(self):
        lines = ["%s (%s): %s" % (self.id, self.level, "FAIL" if self.fails else "PASS")]
        lines += ["  " + i for i in self.info]
        lines += ["  FAIL: " + m for m in self.fails]
        lines += ["  WARN: " + m for m in self.warns]
        return "\n".join(lines)


def _strings(story):
    """(where, kind, text) for every piece of prose: kind is 'de' or 'en'."""
    out = [("title", "de", story["title"]["de"]), ("title", "en", story["title"]["en"])]
    for pi, para in enumerate(story.get("paragraphs", []), 1):
        for si, s in enumerate(para, 1):
            out.append(("paragraph %d sentence %d" % (pi, si), "de", s.get("de", "")))
            out.append(("paragraph %d sentence %d" % (pi, si), "en", s.get("en", "")))
    for qi, q in enumerate(story.get("quiz", []), 1):
        out.append(("quiz %d" % qi, "de", q.get("de", "")))
        out.append(("quiz %d" % qi, "en", q.get("en", "")))
        for o in q.get("opts", []):
            out.append(("quiz %d option" % qi, "de", o))
    for lid, e in story.get("lex", {}).items():
        out.append(("word '%s' gloss" % lid, "en", e.get("gloss", "")))
    return out


def _lookup_forms(lexicon, w):
    forms = lexicon.get("forms", {})
    return forms.get(w) or forms.get(w.lower()) or ([w] if w in lexicon["lemmas"] else None) \
        or ([w.lower()] if w.lower() in lexicon["lemmas"] else None)


def _check_quotes_and_dashes(story, rep):
    bad_dash, bad_en, bad_de, us = [], [], [], []
    for where, kind, text in _strings(story):
        if "—" in text or re.search(r"(?<!\d)–|–(?!\d)", text) or re.search(r"\s-\s", text):
            bad_dash.append(where)
        if kind == "en":
            if '"' in text or "'" in text:
                bad_en.append(where)
            for m in US_SPELLINGS.finditer(text):
                if not US_OK.match(m.group(0)):
                    us.append("%s: '%s'" % (where, m.group(0)))
        else:
            if '"' in text or "'" in text or "”" in text or "«" in text or "»" in text or "‚" in text or "‘" in text:
                bad_de.append(where)
    if bad_dash:
        rep.fail("dash used as a dash (em dash or en dash; use a full stop, comma, colon or semicolon): %s" % "; ".join(bad_dash[:8]))
    if bad_en:
        rep.fail("straight quote or apostrophe in English (use ’ “ ”): %s" % "; ".join(bad_en[:8]))
    if bad_de:
        rep.fail("German quotes must be „ “ and apostrophes ’ (found \" ' ” « » ‚ ‘): %s" % "; ".join(bad_de[:8]))
    if us:
        rep.fail("US spelling in English (use British): %s" % "; ".join(us[:8]))
    # German quote pairing across a paragraph: “ needs an open „, and „ must close
    for pi, para in enumerate(story.get("paragraphs", []), 1):
        depth = 0
        for si, s in enumerate(para, 1):
            for ch in s.get("de", ""):
                if ch == "„":
                    depth += 1
                elif ch == "“":
                    depth -= 1
                    if depth < 0:
                        rep.fail("paragraph %d sentence %d: closing “ with no opening „" % (pi, si))
                        depth = 0
        if depth > 0:
            rep.fail("paragraph %d: opening „ never closed with “" % pi)


def check_story(story, lexicon, library_dir=LIBRARY_DIR, path=None):
    rep = Report(story.get("id", "?"), story.get("level", "?"))
    lex = story.get("lex", {})
    lemmas = lexicon["lemmas"]
    sid = story.get("id", "")

    if story.get("level") not in ("A1", "A2"):
        rep.fail("level must be A1 or A2, found %r" % story.get("level"))
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", sid):
        rep.fail("bad story id %r" % sid)
    if path is not None and pathlib.Path(path).stem != sid:
        rep.fail("file name %s does not match the story id %s" % (pathlib.Path(path).name, sid))

    # duplicate ids
    library_dir = pathlib.Path(library_dir) if library_dir else None
    if library_dir and library_dir.exists():
        for p in sorted(library_dir.glob("*.json")):
            if p.name == "index.json" or (path is not None and p.resolve() == pathlib.Path(path).resolve()):
                continue
            try:
                other = json.loads(p.read_text(encoding="utf-8"))
            except ValueError:
                continue
            if other.get("id") == sid:
                rep.fail("duplicate story id: %s already uses id %s" % (p.name, sid))
        idx = library_dir / "index.json"
        if idx.exists():
            ids = [s.get("id") for s in json.loads(idx.read_text(encoding="utf-8")).get("stories", [])]
            if ids.count(sid) > 1:
                rep.fail("index.json lists %s more than once" % sid)

    paragraphs = story.get("paragraphs", [])
    sentences = [s for p in paragraphs for s in p]
    if not (PARAGRAPHS[0] <= len(paragraphs) <= PARAGRAPHS[1]):
        rep.fail("%d paragraphs (need %d to %d)" % (len(paragraphs), *PARAGRAPHS))
    if not (SENTENCES[0] <= len(sentences) <= SENTENCES[1]):
        rep.fail("%d sentences (need %d to %d)" % (len(sentences), *SENTENCES))

    # tokens: de == joined, lemmas resolvable
    lemma_count = Counter()
    level_tokens = Counter()
    unresolved, a2_words = [], set()
    word_total = 0
    long_sentences = []

    def check_tokens(where, s):
        nonlocal word_total
        toks = s.get("t") or []
        joined = "".join(t.get("w", "") for t in toks)
        if s.get("de") is not None and joined != s["de"]:
            rep.fail("%s: de does not equal the joined tokens (%r vs %r)" % (where, s["de"], joined))
        n = 0
        for t in toks:
            w = t.get("w", "")
            is_word = bool(re.match(r"[^\W\d_]", w))
            if not is_word:
                continue
            n += 1
            lid = t.get("l")
            if lid:
                if lid in lex:
                    kind = lex[lid].get("kind") or lex[lid].get("pos")
                    level_tokens["name" if lex[lid].get("pos") == "name" or kind == "name" else "new"] += 1
                elif lid in lemmas:
                    level_tokens[lemmas[lid].get("cefr") or "none"] += 1
                    if lemmas[lid].get("cefr") == "A2":
                        a2_words.add(lid)
                else:
                    unresolved.append("%s: '%s' -> unknown lemma '%s'" % (where, w, lid))
                    continue
                lemma_count[lid] += 1
            else:
                c = _lookup_forms(lexicon, w)
                if not c:
                    unresolved.append("%s: '%s' has no lemma" % (where, w))
                else:
                    lemma_count[c[0]] += 1
        return n

    for pi, para in enumerate(paragraphs, 1):
        for si, s in enumerate(para, 1):
            where = "paragraph %d sentence %d" % (pi, si)
            n = check_tokens(where, s)
            word_total += n
            if n > LONG_SENTENCE:
                long_sentences.append("%s (%d words)" % (where, n))
    quiz = story.get("quiz", [])
    if not quiz:
        rep.fail("no quiz questions")
    for qi, q in enumerate(quiz, 1):
        where = "quiz %d" % qi
        if q.get("t"):
            check_tokens(where, q)
        else:
            rep.fail("%s: no tokens" % where)
        opts = q.get("opts", [])
        if len(opts) != 3:
            rep.fail("%s: %d options (need 3)" % (where, len(opts)))
        if not isinstance(q.get("a"), int) or isinstance(q.get("a"), bool) or not (0 <= q["a"] < max(len(opts), 1)):
            rep.fail("%s: answer index %r is not an option" % (where, q.get("a")))
        for o in opts:
            for w in re.findall(r"[^\W\d_]+(?:-[^\W\d_]+)*", o):
                if w in lex or (w[:1].isupper() and w in lex) or any(w == e["head"] for e in lex.values()):
                    continue
                if not _lookup_forms(lexicon, w):
                    rep.warn("%s option word '%s' is not in the lexicon (it will not be tappable)" % (where, w))

    for u in unresolved:
        rep.fail("word without a resolvable lemma: " + u)

    if not (WORDS[0] <= word_total <= WORDS[1]):
        rep.fail("%d German words in the story (need %d to %d)" % (word_total, *WORDS))

    # new words and names
    new = [k for k, e in lex.items() if e.get("kind") == "new"]
    names = [k for k, e in lex.items() if e.get("kind") == "name" or e.get("pos") == "name"]
    if len(new) > MAX_NEW:
        rep.fail("%d new words (at most %d): %s" % (len(new), MAX_NEW, ", ".join(new)))
    unused = [k for k in new if lemma_count[k] == 0]
    if unused:
        rep.fail("new word(s) not used in the story: %s" % ", ".join(unused))
    for k in new:
        if k in lemmas:
            rep.fail("new word '%s' is already in the lexicon (%s): use the lexicon entry" % (k, lemmas[k].get("cefr")))
    if len(names) > MAX_NAMES:
        rep.warn("%d names (%s); more than %d is a lot to remember" % (len(names), ", ".join(names), MAX_NAMES))
    for k in names:
        if lemma_count[k] == 0:
            rep.warn("name '%s' is not used" % k)

    # level A1: up to MAX_A2_IN_A1 different A2 words (the Goethe A1 list is minimal: wenn, kalt, wieder
    # are A2 there), listed as a warning; more fails (16 Dec 2026).
    if story.get("level") == "A1" and len(a2_words) > MAX_A2_IN_A1:
        rep.fail("A1 story uses %d A2 words (max %d): %s" % (len(a2_words), MAX_A2_IN_A1, ", ".join(sorted(a2_words))))
    elif story.get("level") == "A1" and a2_words:
        rep.warn("A1 story uses A2 words: %s" % ", ".join(sorted(a2_words)))

    _check_quotes_and_dashes(story, rep)

    # warnings
    if long_sentences:
        rep.warn("sentences over %d words: %s" % (LONG_SENTENCE, "; ".join(long_sentences)))
    story_nouns_once = []
    for lid, c in lemma_count.items():
        e = lex.get(lid) or lemmas.get(lid) or {}
        if c == 1 and e.get("art") and e.get("pos") == "noun" and e.get("kind") != "name":
            story_nouns_once.append(lid)
    if story_nouns_once:
        rep.warn("nouns used only once (recycle key words): %s" % ", ".join(sorted(story_nouns_once)))
    for u in a2_words if story.get("level") == "A2" else []:
        pass

    lv = ", ".join("%s %d" % (k, level_tokens[k]) for k in ("A1", "A2", "new", "name", "none") if level_tokens[k])
    rep.info.append("%d paragraphs, %d sentences, %d words, %d quiz questions" % (len(paragraphs), len(sentences), word_total, len(quiz)))
    rep.info.append("word tokens by level: %s" % (lv or "-"))
    rep.info.append("new words (%d): %s" % (len(new), ", ".join("%s = %s" % (k, lex[k].get("gloss")) for k in new) or "-"))
    rep.info.append("names (%d): %s" % (len(names), ", ".join(names) or "-"))
    return rep


def main(argv):
    args = list(argv)
    lex_path = LEXICON_PATH
    if "--lexicon" in args:
        k = args.index("--lexicon")
        lex_path = pathlib.Path(args[k + 1])
        del args[k:k + 2]
    if len(args) != 1:
        print("usage: story_check.py <story id | path to library json> [--lexicon path]")
        return 1
    arg = args[0]
    p = pathlib.Path(arg)
    if not (p.suffix == ".json" and p.exists()):
        p = LIBRARY_DIR / (arg + ".json")
    if not p.exists():
        print("no such story: %s" % arg)
        return 1
    story = json.loads(p.read_text(encoding="utf-8"))
    lexicon = json.loads(lex_path.read_text(encoding="utf-8"))
    rep = check_story(story, lexicon, library_dir=p.parent, path=p)
    print(rep.text())
    return 1 if rep.fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
