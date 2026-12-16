"""Story read-aloud made on this PC, shipped with the app (docs/STORY-FORMAT.md, "Audio").

Each sentence is spoken by a Microsoft neural German voice through edge-tts (no key), one clip per
sentence, and the clips are joined into one mp3 at app/assets/audio/<id>.mp3. The story's `audio`
block gets the asset path, the voice and one [startMs, endMs] span per sentence (paragraphs flattened
in reading order), measured from the clips' own mp3 frames so they always line up with the sentences.
Adapted from Dongpo Reader's pipeline/audio.py.

    python scripts/make_audio.py app/assets/library/<id>.json [--voice de-DE-ConradNeural]
"""
import asyncio, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "app" / "assets" / "audio"
VOICE = "de-DE-KatjaNeural"
CONCURRENCY = 4
RETRIES = 2
CLIP_TIMEOUT_S = 30
_SPEAKABLE = re.compile(r"[^\W_]")


class AudioError(Exception):
    pass


def sentence_texts(story):
    """One text per sentence, in reading order: the sentence's German text."""
    out = []
    for para in story.get("paragraphs") or []:
        for s in para:
            out.append(s.get("de") or "".join(t.get("w", "") for t in s.get("t") or []))
    return out


_BITRATES = {  # kbps, index 1..14, for (MPEG version 1 | 2/2.5) Layer III
    1: [None, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
    2: [None, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
}
_RATES = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}  # by version bits


def _skip_id3(data):
    if data[:3] == b"ID3" and len(data) >= 10:
        size = (data[6] & 0x7F) << 21 | (data[7] & 0x7F) << 14 | (data[8] & 0x7F) << 7 | (data[9] & 0x7F)
        return 10 + size + (10 if data[5] & 0x10 else 0)
    return 0


def mp3_frames(data):
    """Split an MPEG Layer III stream into audio frames. Returns (frames, total_ms): frames is a list of
    bytes objects, without any ID3 tag or Xing/Info/VBRI header frame (those would mislead a player about
    the joined file's length). Raises AudioError on anything that is not a clean Layer III stream."""
    i = _skip_id3(data)
    frames, samples_ms = [], 0.0
    first = True
    while i + 4 <= len(data):
        h = data[i:i + 4]
        if h[0] != 0xFF or (h[1] & 0xE0) != 0xE0:
            raise AudioError("lost mp3 frame sync at byte %d" % i)
        ver_bits = (h[1] >> 3) & 3          # 3 = MPEG1, 2 = MPEG2, 0 = MPEG2.5, 1 reserved
        layer = (h[1] >> 1) & 3             # 1 = Layer III
        br_idx, sr_idx, pad = h[2] >> 4, (h[2] >> 2) & 3, (h[2] >> 1) & 1
        if ver_bits == 1 or layer != 1 or br_idx in (0, 15) or sr_idx == 3:
            raise AudioError("unsupported mp3 frame at byte %d" % i)
        mpeg1 = ver_bits == 3
        bitrate = _BITRATES[1 if mpeg1 else 2][br_idx] * 1000
        rate = _RATES[ver_bits][sr_idx]
        per_frame = 1152 if mpeg1 else 576
        length = (144 if mpeg1 else 72) * bitrate // rate + pad
        if i + length > len(data):
            break                           # a truncated last frame is dropped
        frame = data[i:i + length]
        if first:
            first = False
            if b"Xing" in frame[:64] or b"Info" in frame[:64] or b"VBRI" in frame[:64]:
                i += length
                continue
        frames.append(frame)
        samples_ms += per_frame * 1000.0 / rate
        i += length
    if not frames:
        raise AudioError("no mp3 frames")
    return frames, samples_ms


def join_clips(clips):
    """Join per-sentence mp3 clips (None for a sentence with nothing to say) into one stream.
    Returns (mp3 bytes, [[startMs, endMs], ...]) with one span per clip, from the frames' own lengths."""
    out, timings, t = [], [], 0.0
    for clip in clips:
        if clip is None:
            timings.append([round(t), round(t)])
            continue
        frames, ms = mp3_frames(clip)
        out.extend(frames)
        timings.append([round(t), round(t + ms)])
        t += ms
    if not out:
        raise AudioError("story has no speech")
    return b"".join(out), timings


async def _edge_clip(text, voice):
    import edge_tts
    data = bytearray()
    async for chunk in edge_tts.Communicate(text, voice).stream():
        if chunk.get("type") == "audio":
            data.extend(chunk["data"])
    if not data:
        raise AudioError("edge-tts returned no audio")
    return bytes(data)


async def _all_clips(texts, voice):
    sem = asyncio.Semaphore(CONCURRENCY)

    async def one(text):
        if not _SPEAKABLE.search(text):
            return None
        last = None
        for _ in range(RETRIES + 1):
            async with sem:
                try:
                    clip = await asyncio.wait_for(_edge_clip(text, voice), CLIP_TIMEOUT_S)
                    mp3_frames(clip)
                    return clip
                except Exception as e:
                    last = e
        raise AudioError("clip failed: %s" % last)

    return await asyncio.gather(*(one(t) for t in texts))


def make(path, voice=VOICE):
    path = pathlib.Path(path)
    story = json.loads(path.read_text(encoding="utf-8"))
    sid = story["id"]
    if not re.fullmatch(r"[A-Za-z0-9_-]+", sid):
        raise AudioError("bad story id")
    texts = sentence_texts(story)
    clips = asyncio.run(_all_clips(texts, voice))
    mp3, timings = join_clips(clips)
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    (AUDIO_DIR / (sid + ".mp3")).write_bytes(mp3)
    story["audio"] = {"url": "assets/audio/%s.mp3" % sid, "voice": voice, "timings": timings}
    path.write_text(json.dumps(story, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    return story["audio"]


if __name__ == "__main__":
    args = sys.argv[1:]
    voice = VOICE
    if "--voice" in args:
        k = args.index("--voice")
        voice = args[k + 1]
        del args[k:k + 2]
    for p in args:
        a = make(p, voice)
        print(p, a["voice"], len(a["timings"]), "sentences,", a["timings"][-1][1] // 1000, "s")
