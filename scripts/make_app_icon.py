"""Builds the placeholder Android launcher icon: a gold "D" in Fraunces Light on the app's dark page
colour. Writes the adaptive icon layers (108 dp) and legacy square and round icons for every density.
Replace once the app has its name and character.

Usage (from the repo root):  python scripts/make_app_icon.py
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'app', 'android', 'app', 'src', 'main', 'res')
FONT = os.path.join(ROOT, 'app', 'assets', 'fonts', 'Fraunces-Light.ttf')
PAGE = (14, 13, 12)
GOLD = (212, 178, 98)
MASTER = 1728  # px for 108 dp
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def foreground():
    im = Image.new('RGBA', (MASTER, MASTER), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    font = ImageFont.truetype(FONT, int(MASTER * 0.5))
    box = d.textbbox((0, 0), 'D', font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    d.text(((MASTER - w) / 2 - box[0], (MASTER - h) / 2 - box[1]), 'D', font=font, fill=GOLD)
    return im


def main():
    fg = foreground()
    bg = Image.new('RGB', (MASTER, MASTER), PAGE)
    full = bg.convert('RGBA')
    full.alpha_composite(fg)
    for name, k in DENSITIES.items():
        folder = os.path.join(RES, 'mipmap-' + name)
        layer = int(108 * k)
        fg.resize((layer, layer), Image.LANCZOS).save(os.path.join(folder, 'ic_launcher_foreground.png'))
        bg.resize((layer, layer), Image.LANCZOS).save(os.path.join(folder, 'ic_launcher_background.png'))
        legacy = int(48 * k)
        # The legacy icon shows the middle 72 of the 108 dp.
        crop = full.crop((MASTER // 6, MASTER // 6, MASTER * 5 // 6, MASTER * 5 // 6)).resize((legacy, legacy), Image.LANCZOS)
        crop.save(os.path.join(folder, 'ic_launcher.png'))
        mask = Image.new('L', (legacy, legacy), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, legacy - 1, legacy - 1), fill=255)
        rnd = Image.new('RGBA', (legacy, legacy), (0, 0, 0, 0))
        rnd.paste(crop, (0, 0), mask)
        rnd.save(os.path.join(folder, 'ic_launcher_round.png'))


if __name__ == '__main__':
    main()
