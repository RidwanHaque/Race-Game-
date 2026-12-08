#!/usr/bin/env python3
"""Prep the hand-made game icons: white JPEG -> transparent, tinted, 256px PNG.

The source icons are flat #3B1D0A on white, exported as JPG (so edges carry JPEG
noise). Keying on luminance and recolouring to one flat brown removes the white
fringe and normalises every icon to the same ink as the UI.

    py -3 prep_racing_icons.py [--src <folder>]
"""
import argparse
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'icons')
DEFAULT_SRC = r'C:\Users\ridwa\Documents\roblox icon packs\racing'
SLUGS = ['boost', 'machine_gun', 'mine', 'missile', 'oil_slick', 'shield']
INK = (59, 29, 10)          # #3B1D0A, the one outline colour
SIZE = 256
PAD = 0.08                  # empty margin on each side, like the pack's icons


def keyed(path):
    im = Image.open(path).convert('RGB')
    px = im.load()
    w, h = im.size
    out = Image.new('RGBA', (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            # distance from white -> alpha; white JPEG noise (>=235) becomes clear
            a = 255 - min(r, g, b)
            a = max(0, min(255, int((a - 8) * 1.35)))
            op[x, y] = (INK[0], INK[1], INK[2], a)
    return out


def fit(im):
    box = im.getbbox()
    if box:
        im = im.crop(box)
    w, h = im.size
    side = int(max(w, h) * (1 + PAD * 2))
    canvas = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - w) // 2, (side - h) // 2))
    return canvas.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--src', default=DEFAULT_SRC)
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    made = 0
    for slug in SLUGS:
        hit = None
        for ext in ('.jpg', '.jpeg', '.png'):
            p = os.path.join(a.src, slug + ext)
            if os.path.isfile(p):
                hit = p
                break
        if not hit:
            print('MISSING', slug)
            continue
        fit(keyed(hit)).save(os.path.join(OUT, slug + '.png'))
        made += 1
        print('ok', slug, '<-', os.path.basename(hit))
    print(f'{made}/{len(SLUGS)} icons -> {OUT}')


if __name__ == '__main__':
    main()
