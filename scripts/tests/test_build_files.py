import json

from story_build import build, read_order


def setup_root(tmp_path, lexicon, text):
    (tmp_path / "app" / "assets" / "library").mkdir(parents=True)
    (tmp_path / "app" / "assets" / "lexicon").mkdir(parents=True)
    (tmp_path / "stories-src").mkdir()
    (tmp_path / "stories-src" / "t.txt").write_text(text, encoding="utf-8")
    return tmp_path


def good_text():
    lines = ["id: t", "title: Test | Test", "level: A1", "tags: a"]
    for n in (5, 5, 5, 5):
        lines.append("#")
        lines += ["Der Hund und das Kind sehen den Mann{Mann} und das Haus. | The dog and the child see the man and the house."] * n
    lines.append("quiz: Wer geht? | Who goes? | *Der Hund / Das Kind / Der Mann")
    return "\n".join(lines) + "\n"


def test_build_writes_story_index_and_order(tmp_path, lexicon):
    root = setup_root(tmp_path, lexicon, good_text())
    msgs = []
    assert build(root / "stories-src" / "t.txt", root=root, audio=False, lexicon=lexicon, out=msgs.append) == 0
    story = json.loads((root / "app/assets/library/t.json").read_text(encoding="utf-8"))
    assert story["schema"] == 1 and len(story["paragraphs"]) == 4 and story["quiz"][0]["a"] == 0
    assert all("".join(t["w"] for t in s["t"]) == s["de"] for p in story["paragraphs"] for s in p)
    idx = json.loads((root / "app/assets/library/index.json").read_text(encoding="utf-8"))
    assert [s["id"] for s in idx["stories"]] == ["t"] and idx["stories"][0]["sentences"] == 20
    assert read_order(root / "stories-src" / "ORDER.txt") == ["t"]


def test_failed_check_writes_nothing(tmp_path, lexicon):
    root = setup_root(tmp_path, lexicon, good_text().replace("level: A1", "level: B1"))
    msgs = []
    assert build(root / "stories-src" / "t.txt", root=root, audio=False, lexicon=lexicon, out=msgs.append) == 1
    assert not (root / "app/assets/library/t.json").exists()
    assert not (root / "app/assets/library/index.json").exists()
    assert any("level must be A1 or A2" in m for m in msgs)


def test_unresolved_word_stops_the_build_with_the_sentence(tmp_path, lexicon):
    root = setup_root(tmp_path, lexicon, good_text().replace("das Haus.", "die Zeitung.", 1))
    msgs = []
    assert build(root / "stories-src" / "t.txt", root=root, audio=False, lexicon=lexicon, out=msgs.append) == 1
    assert any("Zeitung" in m and "Der Hund und das Kind" in m for m in msgs)
    assert not (root / "app/assets/library/t.json").exists()
