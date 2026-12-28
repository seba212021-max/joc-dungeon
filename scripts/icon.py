#!/usr/bin/env python3
"""Generează iconița aplicației: o vatră din cuburi, desenată izometric. Cere Pillow. Utilizare: scripts/icon.py"""
import math, os
from PIL import Image, ImageDraw, ImageFilter
S, K = 2048, 74  # desenat la 2x, apoi micșorat
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'App')

def mix(a, b, t): return tuple(a[i] + (b[i] - a[i]) * max(0, min(1, t)) for i in range(3))
def shade(c, k): return tuple(int(max(0, min(255, v * k))) for v in c)
def rnd(*p): return (math.sin(sum(v * k for v, k in zip(p, (127.1, 311.7, 74.7)))) * 43758.5453) % 1

vox = {}
R = 5
for x in range(-R, R + 1):          # soclul de piatră
    for z in range(-R, R + 1):
        d = max(abs(x), abs(z))
        if abs(x) == R and abs(z) == R: continue
        for y in range(3 if d >= 4 else 2):
            n = rnd(x, y, z)
            vox[x, y, z] = (mix((92, 78, 112), (124, 106, 142), n), False) if d >= 4 else ((255, 120 + 70 * n, 40), True)
for y in range(2, 14):              # flacăra, îngustată și răsucită spre vârf
    t = (y - 2) / 11
    r = 3.5 * (1 - t) ** 0.75 * (1 + 0.35 * math.sin(t * math.pi)) + 0.35
    cx, cz = 0.9 * math.sin(t * 4.4), 0.9 * math.cos(t * 3.4) - 0.9
    for x in range(-4, 5):
        for z in range(-4, 5):
            d = math.hypot(x - cx, z - cz)
            if d <= r:
                k = d / max(r, 0.6)
                u = t * 1.25 + k * 0.12 + rnd(x, y, z) * 0.16 - 0.1  # galben jos, roșu spre vârf
                c = mix((255, 238, 140), (255, 158, 40), u * 2.1) if u < 0.48 else mix((255, 158, 40), (232, 58, 28), (u - 0.48) * 1.9)
                vox[x, y, z] = (c, True)
for x, y, z in ((5, 10, -1), (-3, 9, 2), (-3, 13, -2), (3, 6, -5)): vox[x, y, z] = ((255, 170, 60), True)  # scântei

bg = Image.new('RGB', (S, S)); px = bg.load()
small = Image.new('RGB', (128, 128)); sp = small.load()
for j in range(128):
    for i in range(128):
        d = math.hypot(i - 64, j - 66) / 90
        sp[i, j] = shade(mix((150, 58, 40), (30, 17, 42), d ** 0.8 * 1.25), 1)
im = small.resize((S, S), Image.BICUBIC)

def P(x, y, z): return (S / 2 + (x - z) * K * 0.866, S * 0.675 + (x + z) * K * 0.5 - y * K * 1.0)
def draw(target, only_glow):
    d = ImageDraw.Draw(target)
    for (x, y, z), (c, glow) in sorted(vox.items(), key=lambda v: (v[0][0] + v[0][2] + v[0][1])):
        if only_glow and not glow: continue
        a = [P(x + i - .5, y + j, z + k - .5) for i, j, k in ((0, 1, 0), (1, 1, 0), (1, 1, 1), (0, 1, 1), (1, 0, 0), (1, 0, 1), (0, 0, 1))]
        kt, kl, kr = (1.06, 0.97, 0.86) if glow else (1.15, 0.8, 0.55)
        if not glow: c = mix(c, (255, 140, 60), 0.28 if y == 2 else 0.08)
        if (x, y + 1, z) not in vox: d.polygon([a[0], a[1], a[2], a[3]], fill=shade(c, kt))
        if (x, y, z + 1) not in vox: d.polygon([a[3], a[2], a[5], a[6]], fill=shade(c, kl))
        if (x + 1, y, z) not in vox: d.polygon([a[1], a[2], a[5], a[4]], fill=shade(c, kr))
halo = Image.new('RGB', (S, S)); draw(halo, True)
halo = halo.resize((256, 256)).filter(ImageFilter.GaussianBlur(26)).resize((S, S), Image.BICUBIC)
from PIL import ImageChops
im = ImageChops.add(im, halo, 1.6)
draw(im, False)
im = im.resize((1024, 1024), Image.LANCZOS)
for t, p in (('iPhone', 'ios'), ('Watch', 'watchos')):
    d = os.path.join(root, t, 'Assets.xcassets', 'AppIcon.appiconset')
    im.save(os.path.join(d, 'icon.png'), optimize=True)
    open(os.path.join(d, 'Contents.json'), 'w').write('{"images": [{"filename": "icon.png", "idiom": "universal", "platform": "%s", "size": "1024x1024"}], "info": {"author": "xcode", "version": 1}}\n' % p)
