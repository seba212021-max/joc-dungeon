#!/usr/bin/env python3
"""Strânge imaginile ceasului: pack-atlas.py <dosar brut> <dosar final>.
Cadrele devin WebP, fiecare separat, ca aplicația să citească de pe disc doar ce arată; fundalurile devin WebP întregi.
Mărimea în pixeli nu se schimbă. Cere Pillow cu WebP."""
import io, json, os, struct, sys, zlib
from multiprocessing import Pool
from PIL import Image

# calitatea culorilor și a marginilor: aproape de original; limita ține doar de cât durează copierea pe ceas
ACTOR, BOSS, SCENE, RELIEF = (92, 100), (88, 95), 93, 90
LIMIT_MB = 400
BOSSES = {b['id'] for b in json.load(open(os.path.join(os.path.dirname(__file__), '../Packages/VatraKit/Sources/VatraCore/Resources/bosses.json')))}


def read(p):
    b = open(p, 'rb').read(); assert b[:4] == b'VTR1', p
    n, = struct.unpack_from('<I', b, 4); at, out = 8 + 4 * n, []
    for l in struct.unpack_from('<%dI' % n, b, 8): out.append(b[at:at + l]); at += l
    return json.loads(out[0]), out[1:]


def write(p, head, blobs):
    all_ = [json.dumps(head, separators=(',', ':')).encode()] + blobs
    with open(p, 'wb') as f: f.write(b'VTR1' + struct.pack('<%dI' % (len(all_) + 1), len(all_), *map(len, all_)) + b''.join(all_))


def rgba(b, w, h):
    assert b[0] == 0 and len(b) == w * h * 4 + 1
    return Image.frombytes('RGBA', (w, h), b[1:])


def webp(i, **k):
    o = io.BytesIO(); i.save(o, 'WEBP', method=6, **k); return o.getvalue()


def scene(src, dst):
    h, b = read(src); w, H = h['width'], h['height']
    write(dst, h, [b'\2' + webp(rgba(b[0], w, H).convert('RGB'), quality=SCENE), b'\2' + webp(rgba(b[1], w // 2, H // 2 * 3).convert('RGB'), quality=RELIEF), b'\3' + zlib.compress(b[2][1:], 9)[2:-4], b'\2' + webp(rgba(b[3], w // 2, H // 2).convert('RGB'), lossless=True)])


def sheet(src, dst, name):
    h, b = read(src); pages = [rgba(x, *s) for x, s in zip(b, h['sizes'])]; out, at, seen = [], 0, {}
    q = BOSS if name.split('-')[0] in BOSSES else ACTOR
    for part in ('body', 'shadow'):
        for f in h[part].values():
            i = pages[f['p']].crop((f['x'], f['y'], f['x'] + f['w'], f['y'] + f['h']))
            # obiectele mici (cifre, monede) rămân neatinse
            d = webp(i, lossless=True) if name == 'obiecte' or i.width * i.height < 400 else webp(i, quality=q[0], alpha_quality=q[1])
            if d not in seen: seen[d] = at; out.append(d); at += len(d)
            f.update(p=0, x=0, y=0, at=seen[d], n=len(d))
    write(dst, h, [b''.join(out)])


def job(a):
    s, d, n = a; os.makedirs(d, exist_ok=True); src, dst = os.path.join(s, n), os.path.join(d, n)
    if n.startswith('scena-'): scene(src, dst)
    elif n.startswith('foaie-'): sheet(src, dst, n[6:].removesuffix('.vatra'))
    return n, os.path.getsize(src), os.path.getsize(dst)


if __name__ == '__main__':
    src, dst = sys.argv[1:3]; names = sorted(n for n in os.listdir(src) if n.endswith('.vatra')); size = {'scena': 0, 'foaie': 0}; raw = 0
    names.sort(key=lambda n: -os.path.getsize(os.path.join(src, n)))
    with Pool(int(os.environ.get('NUCLEE', os.cpu_count() or 2))) as p:
        for n, a, b in p.imap_unordered(job, [(src, dst, n) for n in names], chunksize=1): raw += a; size[n[:5]] += b
    mb = sum(size.values()) / 2**20
    print(f"{len(names)} fișiere, {raw / 2**20:.0f} MB -> {mb:.1f} MB (fundaluri {size['scena'] / 2**20:.1f}, personaje {size['foaie'] / 2**20:.1f})")
    if mb > LIMIT_MB: sys.exit(f'Imaginile ceasului au trecut de {LIMIT_MB} MB')
