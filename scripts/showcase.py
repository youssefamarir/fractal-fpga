"""docs/fractal_showcase.png: six frames of the simulated zoom, 2x size."""
import struct, zlib
pal = [bytes(int(c, 16) * 17 for c in l.strip()) for l in open("rtl/palette.mem") if l.strip()]
fr = [[int(x, 16) for x in open("build/zoom/f_%03d.txt" % i).read().split()] for i in (0, 20, 50, 70, 84, 100)]
G, W = 12, 3 * 640 + 4 * 12
gap, rows = b"\x0d\x11\x17", []
blank = b"\0" + gap * W
for r in (0, 3):
    rows += [blank] * G
    for y in range(240):
        line = b"\0" + gap * G + b"".join(b"".join(pal[v] * 2 for v in fr[r+k][y*320:(y+1)*320]) + gap * G for k in range(3))
        rows += [line] * 2
rows += [blank] * G
ch = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
open("docs/fractal_showcase.png", "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", W, len(rows), 8, 2, 0, 0, 0))
    + ch(b"IDAT", zlib.compress(b"".join(rows), 9)) + ch(b"IEND", b""))
