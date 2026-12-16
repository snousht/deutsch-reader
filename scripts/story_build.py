"""Turn a story source file (stories-src/<id>.txt) into the app's story JSON.

    python scripts/story_build.py stories-src/<id>.txt [--no-audio] [--redo-audio]

Format and rules: docs/STORY-AUTHORING.md. The app JSON is described in docs/STORY-FORMAT.md.
The story is checked (scripts/story_check.py) before anything is written; on a FAIL nothing changes.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))

LEXICON_PATH = ROOT / "app" / "assets" / "lexicon" / "lexicon.json"

ARTICLES = ("der", "die", "das")
POS_NAMES = ("verb", "adj", "adv", "prep", "conj", "det", "num", "pron", "particle", "other")


class StoryError(Exception):
    """A problem in the source file, with a message that tells the writer how to fix it."""


# ---------------------------------------------------------------------------------------------
# Tables (documented in docs/STORY-AUTHORING.md)
# ---------------------------------------------------------------------------------------------

# Contractions: surface (lower case) -> (lemma, gloss shown on the word card for this sentence).
CONTRACTIONS = {
    "am": ("an", "at the, by the, on the"),
    "ans": ("an", "to the, onto the"),
    "aufs": ("auf", "onto the, on the"),
    "beim": ("bei", "at the, by the; beim + verb = while doing"),
    "durchs": ("durch", "through the"),
    "fürs": ("für", "for the"),
    "im": ("in", "in the"),
    "ins": ("in", "into the"),
    "übers": ("über", "over the, about the"),
    "ums": ("um", "around the"),
    "vom": ("von", "from the, of the"),
    "zum": ("zu", "to the"),
    "zur": ("zu", "to the"),
}

# Function words with several lemmas in the lexicon: the same lemma every time, so a story's words
# do not depend on the order of a list. A hint in the text overrides all of these.
# (surface in lower case -> lemma id)
FUNCTION_PREFERENCE = {
    # articles and relative pronouns resolve to the determiner "der"; use die{das} etc. for the pronoun
    "der": "der", "die": "der", "das": "der", "den": "der", "dem": "der", "des": "der",
    "derer": "der", "deren": "der", "denen": "der",
    # personal pronouns
    "sie": "sie", "ihm": "er", "ihnen": "sie",
    # genitive/dative forms the lexicon also lists under pronouns
    "seiner": "sein#poss", "ihrer": "ihr#poss", "meiner": "mein", "deiner": "dein",
    "euer": "euer", "unser": "unser", "wessen": "wer",
    # forms of sein / wissen that other lemmas also list
    "wart": "sein", "gewesen": "sein", "weiß": "wissen",
}

# Words decided by the word that follows (see Resolver._poss_decision).
# surface (lower case) -> (possessive lemma, other lemma)
POSSESSIVE_PAIRS = {"sein": ("sein#poss", "sein"), "ihr": ("ihr#poss", "ihr")}

# A plural-looking quantity before a noun whose plural equals its singular (Meter, Fischbrötchen).
QUANTITY_WORDS = {"zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf",
                  "zwölf", "zwanzig", "hundert", "tausend", "viele", "alle", "einige", "mehrere", "wenige"}

# Words that start a sentence or quotation: "Sie" there is "she/they", not formal "you".
OPENING_QUOTE = "„"

SKIP_AUX = {"ist", "hat", "sind", "haben", "wird", "wurde", "war"}


# ---------------------------------------------------------------------------------------------
# Tokeniser
# ---------------------------------------------------------------------------------------------

_LETTER = r"[^\W\d_]"
_TOKEN = re.compile(
    r"(?P<space>\s+)"
    r"|(?P<word>" + _LETTER + r"+(?:[-’']" + _LETTER + r"+)*)(?:\{(?P<hint>[^{}]*)\})?"
    r"|(?P<num>\d+(?:[.,:]\d+)*)(?:\{(?P<nhint>[^{}]*)\})?"
    r"|(?P<punct>.)",
    re.S,
)


class Hint:
    __slots__ = ("lemma", "gloss", "pl")

    def __init__(self, lemma=None, gloss=None, pl=None):
        self.lemma, self.gloss, self.pl = lemma, gloss, pl

    def __repr__(self):
        return "Hint(%r, %r, %r)" % (self.lemma, self.gloss, self.pl)


def parse_hint(raw):
    """'lemma', 'lemma|gloss', 'lemma|pl', '|pl', '|sg', 'lemma|pl|gloss' -> Hint."""
    parts = [p.strip() for p in raw.split("|")]
    h = Hint(lemma=parts[0] or None)
    for p in parts[1:]:
        if p == "pl":
            h.pl = True
        elif p == "sg":
            h.pl = False
        elif p:
            if h.gloss is not None:
                raise StoryError("hint {%s} has two glosses" % raw)
            h.gloss = p
    return h


def tokenise(text):
    """Split one sentence into tokens: [(kind, text, hint)], kind in word / space / punct / num.
    Hints ({...} right after a word) are removed from the text and returned on the word token.
    Joining the token texts gives the sentence with hints stripped and runs of white space as one space."""
    out = []
    for m in _TOKEN.finditer(text):
        if m.group("space"):
            out.append(("space", " ", None))
        elif m.group("word"):
            hint = parse_hint(m.group("hint")) if m.group("hint") is not None else None
            out.append(("word", m.group("word"), hint))
        elif m.group("num"):
            out.append(("num", m.group("num"), None))
        else:
            out.append(("punct", m.group("punct"), None))
    # trim stray spaces at the ends
    while out and out[0][0] == "space":
        out.pop(0)
    while out and out[-1][0] == "space":
        out.pop()
    return out


def strip_hints(text):
    return "".join(t[1] for t in tokenise(text))


# ---------------------------------------------------------------------------------------------
# Source file parser
# ---------------------------------------------------------------------------------------------

class Source:
    def __init__(self):
        self.id = None
        self.title = None          # (de, en)
        self.level = None
        self.tags = []
        self.series = None
        self.new = []              # [(lineno, head, art_or_pos, plural_or_forms, gloss)]
        self.names = []            # [(lineno, head, gloss)]
        self.paragraphs = []       # [[(lineno, de_raw, en)]]
        self.quiz = []             # [(lineno, de_raw, en, opts, answer_index)]


def _split_pipes(s, n, lineno, what):
    parts = [p.strip() for p in s.split("|")]
    if len(parts) != n:
        raise StoryError("line %d: %s needs %d parts separated by ' | ', found %d" % (lineno, what, n, len(parts)))
    return parts


def split_sentence(line, lineno):
    """'German | English' -> (german_raw, english). Pipes inside {hints} belong to the hint."""
    masked, saved = [], []

    def hide(m):
        saved.append(m.group(0))
        return "\x00%d\x00" % (len(saved) - 1)

    masked = re.sub(r"\{[^{}]*\}", hide, line)
    parts = [p.strip() for p in masked.split(" | ")]
    if len(parts) != 2 or not parts[0] or not parts[1]:
        raise StoryError("line %d: a sentence line is 'German | English' (with spaces around the bar): %s" % (lineno, line))
    unhide = lambda s: re.sub(r"\x00(\d+)\x00", lambda m: saved[int(m.group(1))], s)
    return unhide(parts[0]), unhide(parts[1])


def parse_source(text):
    src = Source()
    para = None
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("//"):
            continue
        if line == "#":
            para = []
            src.paragraphs.append(para)
            continue
        m = re.match(r"^(id|title|level|tags|series|new|name|quiz):\s*(.*)$", line)
        if m:
            key, val = m.group(1), m.group(2).strip()
            if key == "id":
                src.id = val
            elif key == "title":
                src.title = tuple(_split_pipes(val, 2, lineno, "title"))
            elif key == "level":
                src.level = val
            elif key == "tags":
                src.tags = [t.strip() for t in val.split(",") if t.strip()]
            elif key == "series":
                sid, part = _split_pipes(val, 2, lineno, "series")
                if not part.isdigit():
                    raise StoryError("line %d: series part must be a number" % lineno)
                src.series = {"id": sid, "part": int(part)}
            elif key == "name":
                if "=" not in val:
                    raise StoryError("line %d: name: Head = gloss" % lineno)
                head, gloss = [p.strip() for p in val.split("=", 1)]
                if not head or not gloss:
                    raise StoryError("line %d: name: Head = gloss" % lineno)
                src.names.append((lineno, head, gloss))
            elif key == "new":
                if "=" not in val:
                    raise StoryError("line %d: new: Lemma = art | plural | gloss  (or  = verb | forms | gloss)" % lineno)
                head, rest = [p.strip() for p in val.split("=", 1)]
                a, b, gloss = _split_pipes(rest, 3, lineno, "new: entry")
                if not head or not gloss:
                    raise StoryError("line %d: new: entry needs a lemma and a gloss" % lineno)
                if a not in ARTICLES and a not in POS_NAMES:
                    raise StoryError("line %d: new: '%s' must be der, die, das or one of %s" % (lineno, a, ", ".join(POS_NAMES)))
                if a in ARTICLES and not b:
                    raise StoryError("line %d: new: noun %s needs a plural (or 'no plural')" % (lineno, head))
                src.new.append((lineno, head, a, b, gloss))
            elif key == "quiz":
                src.quiz.append(_parse_quiz(val, lineno))
            continue
        if para is None:
            raise StoryError("line %d: text before the first '#' paragraph marker: %s" % (lineno, line))
        de, en = split_sentence(line, lineno)
        para.append((lineno, de, en))
    for field, name in ((src.id, "id"), (src.title, "title"), (src.level, "level")):
        if not field:
            raise StoryError("the file has no '%s:' line" % name)
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", src.id):
        raise StoryError("id '%s' must be lower case letters, digits and hyphens" % src.id)
    src.paragraphs = [p for p in src.paragraphs if p]
    return src


def _parse_quiz(val, lineno):
    de, en, opts_raw = _split_pipes(val, 3, lineno, "quiz")
    opts_in = [o.strip() for o in opts_raw.split(" / ")]
    opts, answer = [], None
    for i, o in enumerate(opts_in):
        if o.startswith("*"):
            if answer is not None:
                raise StoryError("line %d: more than one * (right answer) in the quiz" % lineno)
            answer = i
            o = o[1:].strip()
        opts.append(o)
    if answer is None:
        raise StoryError("line %d: mark the right quiz option with *" % lineno)
    return (lineno, de, en, opts, answer)


# ---------------------------------------------------------------------------------------------
# Story-level words (new: and name:)
# ---------------------------------------------------------------------------------------------

def story_lex_entries(src):
    """{lemma id: lex entry} in the order names then new words, as the app reads them."""
    lex = {}
    for lineno, head, gloss in src.names:
        if head in lex:
            raise StoryError("line %d: '%s' is listed twice" % (lineno, head))
        lex[head] = {"head": head, "art": None, "pos": "name", "plural": None, "forms": None,
                     "gloss": gloss, "cefr": None, "kind": "name"}
    for lineno, head, a, b, gloss in src.new:
        if head in lex:
            raise StoryError("line %d: '%s' is listed twice" % (lineno, head))
        if a in ARTICLES:
            entry = {"head": head, "art": a, "pos": "noun", "plural": b, "forms": None}
        else:
            entry = {"head": head, "art": None, "pos": a, "plural": None, "forms": b or None}
        entry.update({"gloss": gloss, "cefr": None, "kind": "new"})
        lex[head] = entry
    return lex


def _stem(head):
    if head.endswith("en"):
        return head[:-2]
    if head.endswith("n"):
        return head[:-1]
    return head


def surface_forms(entry):
    """Inflected forms a story's own word may appear as: [(surface, priority)], lower priority wins."""
    head, pos = entry["head"], entry["pos"]
    forms = {head: 0}

    def add(s, p=5):
        if s and s not in forms:
            forms[s] = p

    if pos == "name":
        add(head + "s", 1)
    elif pos == "noun":
        plural = entry.get("plural")
        if plural and plural != "no plural":
            add(plural, 1)
            if not plural.endswith("n"):
                add(plural + "n", 2)
        for suffix in ("s", "es", "n", "en"):
            add(head + suffix, 3)
    elif pos == "verb":
        line = entry.get("forms") or ""
        parts = [p.strip() for p in line.split("·") if p.strip()]
        prefix = None
        for i, part in enumerate(parts):
            toks = [t for t in part.split() if t not in SKIP_AUX]
            if not toks:
                continue
            add(toks[0], 1)
            if i == 0 and len(toks) > 1:
                prefix = toks[-1]
            if i > 0 and len(toks) == 1:
                add(toks[0], 1)
        bases = [head]
        if prefix and head.startswith(prefix):
            bases.append(head[len(prefix):])
            add(prefix + "zu" + head[len(prefix):], 2)
        for base in bases:
            st = _stem(base)
            for suf in ("e", "st", "t", "et", "en", "est", "te", "test", "ten", "tet"):
                add(st + suf, 4)
            add("ge" + st + "t", 4)
        add("zu" + head, 4)
    elif pos == "adj":
        line = entry.get("forms") or ""
        for part in line.split("·"):
            toks = [t for t in part.split() if t != "am"]
            if toks:
                add(toks[-1], 1)
        for base in {head} | {k for k in list(forms)}:
            for suf in ("e", "en", "em", "er", "es"):
                add(base + suf, 2)
        for degree in ("er", "st"):
            for suf in ("", "e", "en", "em", "er", "es"):
                add(head + degree + suf, 4)
    return forms


def build_story_surfaces(story_lex):
    """{surface: lemma id}; an exact head wins over a generated form, and two lemmas that generate the
    same surface at the same priority make it ambiguous (the writer then adds a hint)."""
    best = {}
    for lid, entry in story_lex.items():
        for surf, prio in surface_forms(entry).items():
            best.setdefault(surf, []).append((prio, lid))
    out = {}
    for surf, lst in best.items():
        lst.sort()
        if len(lst) > 1 and lst[0][0] == lst[1][0]:
            out[surf] = None  # ambiguous
        else:
            out[surf] = lst[0][1]
    return out


# ---------------------------------------------------------------------------------------------
# Lemma resolution
# ---------------------------------------------------------------------------------------------

class ResolveError(Exception):
    pass


class Resolver:
    def __init__(self, lexicon, story_lex=None):
        self.lemmas = lexicon["lemmas"]
        self.forms = lexicon.get("forms", {})
        self.story = story_lex or {}
        self.story_surf = build_story_surfaces(self.story)

    # -- lookup helpers ------------------------------------------------------------------
    def entry(self, lid):
        return self.story.get(lid) or self.lemmas.get(lid)

    def describe(self, lid):
        e = self.entry(lid)
        if not e:
            return lid
        return "%s (%s %s: %s)" % (lid, e.get("pos"), e.get("cefr") or "-", e.get("gloss"))

    def _story_lookup(self, surface):
        for s in (surface, surface[:1].lower() + surface[1:]):
            if s in self.story_surf:
                lid = self.story_surf[s]
                if lid is None:
                    raise ResolveError("'%s' fits several of this story's own new:/name: words; add a hint" % surface)
                if s != surface and self.story[lid]["pos"] in ("noun", "name"):
                    continue
                return lid
        return None

    def lexicon_candidates(self, surface):
        """Lemma ids for a surface form: (a) lemma id equal to the word, (b) forms map exact,
        (c) lower case (sentence-initial capitals): lemma id, then forms map. [] when none."""
        if surface in self.lemmas:
            return [surface]
        if surface in self.forms:
            return list(self.forms[surface])
        low = surface.lower()
        if low != surface:
            if low in self.lemmas:
                return [low]
            if low in self.forms:
                return list(self.forms[low])
        if "’" in surface or "'" in surface:  # geht’s -> geht
            base = re.split(r"[’']", surface)[0]
            if base:
                return self.lexicon_candidates(base)
        return []

    def pick(self, cands):
        """One lemma from several, or None. Rule: a plain verb that the other (separable compound)
        verbs end with, e.g. sehen among aussehen, ansehen, fernsehen."""
        if len(cands) == 1:
            return cands[0]
        if all((self.entry(c) or {}).get("pos") == "verb" for c in cands):
            for c in cands:
                if all(o == c or o.endswith(c) for o in cands):
                    return c
        return None

    def pos_of_word(self, surface):
        """Set of parts of speech a word could have (used to look at the word after sein/ihr)."""
        try:
            lid = self._story_lookup(surface)
        except ResolveError:
            lid = None
        if lid:
            return {self.story[lid]["pos"]}
        return {(self.lemmas.get(c) or {}).get("pos") for c in self.lexicon_candidates(surface)} - {None}

    def _poss_decision(self, surface, nxt):
        """Possessive or not, from the next token: ('word', text) | ('end', None) | ('num', text)."""
        kind, text = nxt
        if kind == "num":
            return True
        if kind == "end":
            return False
        if text[:1].isupper():
            return True
        pos = self.pos_of_word(text)
        if pos and pos <= {"adj", "num"}:
            return True
        if pos and not (pos & {"adj", "noun", "num"}):
            return False
        return None

    # -- the main entry -----------------------------------------------------------------
    def resolve(self, surface, hint=None, first=False, nxt=("end", None)):
        """Returns (lemma id, gloss or None). Raises ResolveError with advice for the writer."""
        if hint and hint.lemma:
            if not self.entry(hint.lemma):
                raise ResolveError("hint {%s}: no such lemma id in the lexicon or this story's words" % hint.lemma)
            return hint.lemma, None

        lid = self._story_lookup(surface)
        if lid:
            return lid, None

        low = surface.lower()
        # formal Sie: capital S away from the start of a sentence or quotation
        if surface == "Sie" and not first and "Sie" in self.lemmas:
            return "Sie", None
        if surface in ("Ihnen",) and not first and "Sie" in self.lemmas:
            return "Sie", None

        if low in POSSESSIVE_PAIRS:
            poss, other = POSSESSIVE_PAIRS[low]
            if poss in self.lemmas and other in self.lemmas:
                d = self._poss_decision(low, nxt)
                if d is None:
                    raise ResolveError(
                        "'%s' could be %s or %s, depending on the next word. Add a hint: %s{%s} for the possessive, "
                        "or %s{%s} for the other" % (surface, self.describe(poss), self.describe(other), surface, poss, surface, other))
                return (poss if d else other), None

        if low in FUNCTION_PREFERENCE and FUNCTION_PREFERENCE[low] in self.lemmas:
            return FUNCTION_PREFERENCE[low], None

        if low in CONTRACTIONS:
            lemma, gloss = CONTRACTIONS[low]
            if lemma in self.lemmas:
                return lemma, gloss

        cands = self.lexicon_candidates(surface)
        if not cands:
            raise ResolveError("no lemma found for '%s'. If it is a new word add a 'new:' line (or 'name:' for a name); "
                               "if it is an inflected form of a lexicon word add a hint, e.g. %s{lemma}" % (surface, surface))
        picked = self.pick(cands)
        if picked:
            return picked, None
        raise ResolveError("'%s' has several possible lemmas: %s. Add a hint, e.g. %s{%s}"
                           % (surface, "; ".join(self.describe(c) for c in cands), surface, cands[0]))


# ---------------------------------------------------------------------------------------------
# Sentence and story assembly
# ---------------------------------------------------------------------------------------------

def _plural_flag(resolver, lid, surface, hint, prev):
    """pl for a noun token: from the hint, else a clearly plural form, else (plural equals singular) from
    the word before it; None when the app can work it out itself."""
    entry = resolver.entry(lid)
    if not entry or not entry.get("art"):
        return None
    if hint and hint.pl is not None:
        return hint.pl
    head, plural = entry["head"], entry.get("plural")
    if not plural or plural == "no plural":
        return None
    if plural == head:
        if surface != head:
            return None
        return bool(prev and (prev[0] == "num" or (prev[0] == "word" and prev[1].lower() in QUANTITY_WORDS)))
    if surface != head and (surface == plural or surface == plural + "n"):
        return True
    return None


def build_sentence(resolver, de_raw, en, lineno, errors):
    toks = tokenise(de_raw)
    out, text = [], []
    first = True
    n = len(toks)
    for i, (kind, s, hint) in enumerate(toks):
        text.append(s)
        if kind != "word":
            out.append({"w": s})
            if s == OPENING_QUOTE:
                first = True
            continue
        j = i + 1
        while j < n and toks[j][0] == "space":
            j += 1
        if j >= n or toks[j][0] == "punct":
            nxt = ("end", None)
        elif toks[j][0] == "num":
            nxt = ("num", toks[j][1])
        else:
            nxt = ("word", toks[j][1])
        k = i - 1
        while k >= 0 and toks[k][0] == "space":
            k -= 1
        prev = toks[k] if k >= 0 else None
        try:
            lid, gloss = resolver.resolve(s, hint, first, nxt)
        except ResolveError as e:
            errors.append('line %d: "%s": %s' % (lineno, de_raw, e))
            out.append({"w": s})
            first = False
            continue
        first = False
        d = {"w": s, "l": lid}
        g = (hint.gloss if hint and hint.gloss else gloss)
        if g:
            d["g"] = g
        pl = _plural_flag(resolver, lid, s, hint, prev)
        if pl is not None:
            d["pl"] = pl
        out.append(d)
    return {"de": "".join(text), "en": en, "t": out}


def build_story(src, lexicon, existing_version=None):
    """Source -> (story dict, errors). Errors is a list of messages; the story is only complete without them."""
    story_lex = story_lex_entries(src)
    for lid in story_lex:
        e = lexicon["lemmas"].get(lid)
        if e and story_lex[lid]["kind"] == "new":
            raise StoryError("new: '%s' is already in the lexicon (%s, %s: %s); use it without a new: line"
                             % (lid, e.get("pos"), e.get("cefr"), e.get("gloss")))
    resolver = Resolver(lexicon, story_lex)
    errors = []
    paragraphs = []
    for para in src.paragraphs:
        paragraphs.append([build_sentence(resolver, de, en, ln, errors) for ln, de, en in para])
    quiz = []
    for ln, de, en, opts, a in src.quiz:
        s = build_sentence(resolver, de, en, ln, errors)
        quiz.append({"de": s["de"], "en": en, "t": s["t"], "opts": opts, "a": a})
    story = {
        "schema": 1,
        "id": src.id,
        "version": existing_version or 1,
        "title": {"de": src.title[0], "en": src.title[1]},
        "level": src.level,
        "tags": src.tags,
    }
    if src.series:
        story["series"] = src.series
    story.update({"lex": story_lex, "paragraphs": paragraphs, "quiz": quiz})
    return story, errors


# ---------------------------------------------------------------------------------------------
# Files: library JSON, index, ORDER.txt, audio
# ---------------------------------------------------------------------------------------------

def dump_json(obj):
    return json.dumps(obj, ensure_ascii=False, indent=1) + "\n"


def read_order(path):
    if not path.exists():
        return []
    return [l.strip() for l in path.read_text(encoding="utf-8").splitlines() if l.strip() and not l.strip().startswith("//")]


def update_index(root, story, order_ids):
    """Rebuild index.json: ids in ORDER.txt order, then any other existing entries as they were."""
    lib = root / "app" / "assets" / "library"
    idx_path = lib / "index.json"
    old = json.loads(idx_path.read_text(encoding="utf-8")) if idx_path.exists() else {"schema": 1, "stories": []}
    old_by_id = {s["id"]: s for s in old.get("stories", [])}

    def entry_for(sid):
        p = lib / (sid + ".json")
        if not p.exists():
            return None
        s = json.loads(p.read_text(encoding="utf-8"))
        e = {"id": s["id"], "title": s["title"], "level": s["level"], "tags": s.get("tags", []),
             "sentences": sum(len(par) for par in s["paragraphs"])}
        if s.get("series"):
            e["series"] = s["series"]
        return e

    stories, seen = [], set()
    for sid in order_ids:
        e = entry_for(sid)
        if e and sid not in seen:
            stories.append(e)
            seen.add(sid)
    for sid, e in old_by_id.items():
        if sid not in seen:
            stories.append(e)
            seen.add(sid)
    idx_path.write_text(dump_json({"schema": 1, "stories": stories}), encoding="utf-8", newline="\n")


def build(src_path, root=ROOT, audio=True, redo_audio=False, lexicon=None, out=print):
    """Build one story. Returns 0 on success, 1 on a source or check failure, 2 when only the audio failed."""
    import story_check
    root = pathlib.Path(root)
    src_path = pathlib.Path(src_path)
    if not src_path.exists():
        alt = root / "stories-src" / (src_path.name if src_path.suffix else src_path.name + ".txt")
        if alt.exists():
            src_path = alt
    try:
        src = parse_source(src_path.read_text(encoding="utf-8"))
    except StoryError as e:
        out("%s: %s" % (src_path.name, e))
        return 1
    if src_path.stem != src.id:
        out("%s: the file name must be the story id (%s.txt)" % (src_path.name, src.id))
        return 1
    if lexicon is None:
        lexicon = json.loads((root / "app" / "assets" / "lexicon" / "lexicon.json").read_text(encoding="utf-8"))
    lib = root / "app" / "assets" / "library"
    target = lib / (src.id + ".json")
    old = json.loads(target.read_text(encoding="utf-8")) if target.exists() else None
    try:
        story, errors = build_story(src, lexicon, old.get("version") if old else None)
    except StoryError as e:
        out("%s: %s" % (src_path.name, e))
        return 1
    if errors:
        out("%s: %d word(s) could not be resolved; nothing written:" % (src.id, len(errors)))
        for e in errors:
            out("  " + e)
        return 1
    report = story_check.check_story(story, lexicon, library_dir=lib, path=target)
    out(report.text())
    if report.fails:
        out("nothing written")
        return 1

    # keep the existing audio when the sentences are unchanged
    import make_audio
    if old and old.get("audio") and make_audio.sentence_texts(old) == make_audio.sentence_texts(story) \
            and (root / "app" / "assets" / "audio" / (src.id + ".mp3")).exists() and not redo_audio:
        story["audio"] = old["audio"]
        audio_done = True
    else:
        audio_done = False
    lib.mkdir(parents=True, exist_ok=True)
    target.write_text(dump_json(story), encoding="utf-8", newline="\n")
    order_path = root / "stories-src" / "ORDER.txt"
    order = read_order(order_path)
    if src.id not in order:
        order.insert(0, src.id)
        order_path.parent.mkdir(parents=True, exist_ok=True)
        order_path.write_text("\n".join(order) + "\n", encoding="utf-8", newline="\n")
        out("added %s to stories-src/ORDER.txt (top = newest first)" % src.id)
    update_index(root, story, order)
    out("wrote %s and library/index.json" % target.relative_to(root))
    if audio_done:
        out("audio unchanged (sentences are the same); use --redo-audio to remake it")
    elif audio:
        try:
            make_audio.make(target)
            out("audio made")
        except Exception as e:  # edge-tts needs the network
            out("AUDIO FAILED: %s (the story JSON is written; run scripts/make_audio.py on it)" % e)
            return 2
    else:
        out("--no-audio: the story has no audio block yet")
    return 0


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    flags = {a for a in argv if a.startswith("--")}
    unknown = flags - {"--no-audio", "--redo-audio"}
    if unknown or len(args) != 1:
        print("usage: story_build.py stories-src/<id>.txt [--no-audio] [--redo-audio]")
        return 1
    return build(args[0], audio="--no-audio" not in flags, redo_audio="--redo-audio" in flags)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
