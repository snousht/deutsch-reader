"""Builds the Dongpo Reader Android launcher icon (approved 9 Dec 2026, option A, no glow).

Plum blossom from the 东坡 portrait background on silk, with 东坡 in cinnabar brush characters.
Writes the adaptive icon layers (108 dp) and legacy square and round icons for every density.

Usage (from the repo root, Windows):
  py -3 scripts/make_app_icon.py <path to MaShanZheng-Regular.ttf> [<portrait jpeg>]

Font: Ma Shan Zheng by Ma Shan Zheng, SIL Open Font License 1.1, from
https://github.com/google/fonts/tree/main/ofl/mashanzheng. The OFL allows the font to be
used in and bundled with an app; the icon only contains rendered glyphs, not the font.
The font file is not kept in the repo; download it again to rebuild.
Source art: docs/visual-reference/dongpo-portrait-v2.jpeg (864x1152), top-right crop.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'app', 'android', 'app', 'src', 'main', 'res')

CINNABAR = (184, 67, 46)  # DongpoColors primary
SILK = (236, 226, 204)
CROP = (560, 0, 864, 304)  # plum blossom only, clear of 东坡's figure
CHAR_DP = 31               # each character fits a 31 dp box; the stack sits inside the 66 dp safe zone
GAP_DP = 0.3
BOLD_DP = 0                 # original brush weight (Conor, 9 Dec 2026)
MASTER = 1728              # px for 108 dp (16 px per dp), downsampled for each density

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def background(src, size):
    art = Image.open(src).convert('RGB').crop(CROP).resize((size, size), Image.LANCZOS)
    return Image.blend(art, Image.new('RGB', art.size, SILK), 0.35)  # quieten the pattern


def glyph(font, ch, box):
    f = ImageFont.truetype(font, 1024)
    m = Image.new('L', (2048, 2048), 0)
    ImageDraw.Draw(m).text((512, 512), ch, font=f, fill=255)
    m = m.crop(m.getbbox())
    s = min(box / m.width, box / m.height)
    return m.resize((round(m.width * s), round(m.height * s)), Image.LANCZOS)


def foreground(font, size):
    dp = size / 108
    a, b = glyph(font, '东', CHAR_DP * dp), glyph(font, '坡', CHAR_DP * dp)
    mask = Image.new('L', (size, size), 0)
    top = size / 2 - (a.height + GAP_DP * dp + b.height) / 2
    mask.paste(a, (round(size / 2 - a.width / 2), round(top)))
    mask.paste(b, (round(size / 2 - b.width / 2), round(top + a.height + GAP_DP * dp)))
    # blur, then re-threshold low with a narrow ramp: thicker strokes, crisp edges
    if BOLD_DP:
        mask = mask.filter(ImageFilter.GaussianBlur(BOLD_DP * dp * 1.6))
        mask = mask.point(lambda v: 0 if v < 40 else 255 if v > 90 else int((v - 40) * 255 / 50))
    layer = Image.new('RGBA', (size, size), CINNABAR + (0,))
    layer.putalpha(mask)
    return layer


def legacy(full, px, shape):
    """Pre-Android 8 icon: the 72 dp viewport, masked, padded like the stock 48 dp grid."""
    s = full.width
    m = round(s * 18 / 108)
    view = full.crop((m, m, s - m, s - m))
    big = px * 4
    inner = round(big * 44 / 48)  # 2 dp margin each side, as in the stock legacy icons
    view = view.resize((inner, inner), Image.LANCZOS)
    mask = Image.new('L', (inner, inner), 0)
    d = ImageDraw.Draw(mask)
    if shape == 'round':
        d.ellipse([0, 0, inner - 1, inner - 1], fill=255)
    else:
        d.rounded_rectangle([0, 0, inner - 1, inner - 1], radius=inner * 0.18, fill=255)
    out = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    off = (big - inner) // 2
    out.paste(view, (off, off), mask)
    return out.resize((px, px), Image.LANCZOS)


def main():
    font = sys.argv[1]
    src = sys.argv[2] if len(sys.argv) > 2 else os.path.join(
        ROOT, 'docs', 'visual-reference', 'dongpo-portrait-v2.jpeg')
    bg = background(src, MASTER)
    fg = foreground(font, MASTER)
    full = Image.alpha_composite(bg.convert('RGBA'), fg)
    for name, k in DENSITIES.items():
        d = os.path.join(RES, f'mipmap-{name}')
        os.makedirs(d, exist_ok=True)
        layer = round(108 * k)
        bg.resize((layer, layer), Image.LANCZOS).save(os.path.join(d, 'ic_launcher_background.png'), optimize=True)
        fg.resize((layer, layer), Image.LANCZOS).save(os.path.join(d, 'ic_launcher_foreground.png'), optimize=True)
        icon = round(48 * k)
        legacy(full, icon, 'square').save(os.path.join(d, 'ic_launcher.png'), optimize=True)
        legacy(full, icon, 'round').save(os.path.join(d, 'ic_launcher_round.png'), optimize=True)
    print('written to', RES)


if __name__ == '__main__':
    main()
