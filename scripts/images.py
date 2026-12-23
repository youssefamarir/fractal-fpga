"""Palette, PNG and GIF helpers. Standard library only.
  images.py palette OUT.mem
  images.py gif PALETTE.mem OUT.gif W H FRAME.txt...     (hex iteration per pixel)
  images.py png IN.ppm OUT.png                           (ASCII P3)
"""
import math, struct, sys, zlib

STOPS = [(0, (0, 7, 100)), (.16, (32, 107, 203)), (.42, (237, 255, 255)),
         (.6425, (255, 170, 0)), (.8575, (60, 10, 30)), (1, (0, 7, 100))]

def color(i):
    if i == 255: return (0, 0, 0)
    p = (math.sqrt(i) * 0.19) % 1.0
    for (a, ca), (b, cb) in zip(STOPS, STOPS[1:]):
        if p <= b:
            f = (p - a) / (b - a)
            return tuple(round((x + (y - x) * f) / 17) for x, y in zip(ca, cb))

def load_palette(path):
    return [tuple(int(c, 16) * 17 for c in l.strip()) for l in open(path) if l.strip()]

def lzw(data):
    out, acc, n = bytearray(), 0, 0
    def reset(): return {bytes([i]): i for i in range(256)}, 258, 9
    table, nxt, size = reset()
    def emit(c):
        nonlocal acc, n
        acc |= c << n; n += size
        while n >= 8: out.append(acc & 255); acc >>= 8; n -= 8
    emit(256); cur = b""
    for v in data:
        k = cur + bytes([v])
        if k in table: cur = k; continue
        emit(table[cur])
        if nxt < 4096:
            table[k] = nxt; nxt += 1
            if nxt > (1 << size) and size < 12: size += 1
        else:
            emit(256); table, nxt, size = reset()
        cur = bytes([v])
    emit(table[cur]); emit(257)
    if n: out.append(acc & 255)
    return bytes(out)

def gif(pal, out, w, h, files, scale=2):
    W, H = w * scale, h * scale
    b = bytearray(b"GIF89a" + struct.pack("<HHBBB", W, H, 0xF7, 0, 0))
    for c in pal: b += bytes(c)
    b += b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00"
    for k, f in enumerate(files):
        px = [int(x, 16) for x in open(f).read().split()]
        assert len(px) == w * h, (f, len(px))
        big = bytearray()
        for y in range(h):
            big += bytes(v for v in px[y*w:(y+1)*w] for _ in range(scale)) * scale
        delay = 80 if k in (0, len(files) - 1) else 8
        b += b"\x21\xf9\x04\x00" + struct.pack("<H", delay) + b"\x00\x00"
        b += b"\x2c" + struct.pack("<HHHHB", 0, 0, W, H, 0) + b"\x08"
        d = lzw(big)
        for i in range(0, len(d), 255): b += bytes([len(d[i:i+255])]) + d[i:i+255]
        b += b"\x00"
    open(out, "wb").write(b + b"\x3b")

def png(src, out):
    t = open(src).read().split()
    w, h, m = int(t[1]), int(t[2]), int(t[3])
    v = bytes(int(x) * 255 // m for x in t[4:])
    assert len(v) == w * h * 3
    raw = b"".join(b"\0" + v[y*w*3:(y+1)*w*3] for y in range(h))
    ch = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    open(out, "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                          + ch(b"IDAT", zlib.compress(raw, 9)) + ch(b"IEND", b""))

a = sys.argv
if a[1] == "palette": open(a[2], "w").writelines("%x%x%x\n" % color(i) for i in range(256))
elif a[1] == "gif": gif(load_palette(a[2]), a[3], int(a[4]), int(a[5]), a[6:])
elif a[1] == "png": png(a[2], a[3])
