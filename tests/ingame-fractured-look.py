"""Pixel maths for tests/ingame-fractured-look.sh. Prints "key value..." lines.
usage: ingame-fractured-look.py slots RAW UI.json | piece RAW SHOT EMPTY | pair RAW A B EMPTY | magenta FILE | zoom RAW OUT SHOT:x0,y0,x1,y1..."""
import json
import sys
from PIL import Image, ImageChops, ImageFilter

NAMES = ["debris", "iron", "diamond", "untagged", "modded"]


def mdiff(a, b):  # per-pixel max_rgb(|a - b|) as an L image
    r, g, bl = ImageChops.difference(a, b).split()
    return ImageChops.lighter(ImageChops.lighter(r, g), bl)


def stats(img, mask):  # chroma spread, mean saturation, mean colour of the masked pixels
    px, mk = img.load(), mask.load()
    pts = [px[x, y] for y in range(img.height) for x in range(img.width) if mk[x, y]]
    if not pts:
        return 0.0, 0.0, (0, 0, 0)
    rs, bs, sat = [], [], []
    for r, g, b in pts:
        s = (r + g + b) or 1
        rs.append(r / s)
        bs.append(b / s)
        sat.append((max(r, g, b) - min(r, g, b)) / (max(r, g, b) or 1))
    n = len(pts)
    mr, mb = sum(rs) / n, sum(bs) / n
    spread = (sum((v - mr) ** 2 for v in rs) / n + sum((v - mb) ** 2 for v in bs) / n) ** 0.5
    mean = tuple(sum(p[i] for p in pts) / n for i in range(3))
    return spread, sum(sat) / n, mean


def slots(raw, uij):
    ui = json.load(open(uij))
    a = Image.open(raw + "/inv.png").convert("RGB")
    e = Image.open(raw + "/inv-empty.png").convert("RGB")
    sx = a.width / ui["gui_size"][0]
    b = {w["id"]: w["bounds"] for w in ui["widgets"] if w["kind"] == "slot"}
    crops, masks = {}, {}
    for i, n in enumerate(NAMES):
        x, y = b["slot-%d" % i][:2]
        box = tuple(int(round(v * sx)) for v in (x, y, x + 16, y + 16))
        ca, ce = a.crop(box), e.crop(box)
        crops[n] = ca
        masks[n] = mdiff(ca, ce).point(lambda v: 255 if v > 8 else 0)
        s = ca.width
        k = int(round(2 * sx))  # a 2x2 GUI-pixel patch in each corner of the slot
        bad = sum(mdiff(ca, ce).crop(p).point(lambda v: 255 if v > 3 else 0).histogram()[255]
                  for p in [(0, 0, k, k), (s - k, 0, s, k), (0, s - k, k, s), (s - k, s - k, s, s)])
        px = ca.load()
        yellow = sum(1 for yy in range(ca.height) for xx in range(ca.width)
                     if px[xx, yy][0] > 200 and px[xx, yy][1] > 150 and px[xx, yy][2] < 110)
        opaque = masks[n].histogram()[255]
        spread, sat, mean = stats(ca, masks[n])
        print(n, "opaque", opaque, "total", ca.width * ca.height, "corner_changed", bad, "yellow", yellow,
              "spread %.4f sat %.3f" % (spread, sat), "mean %d,%d,%d" % tuple(mean))
    for i, p in enumerate(NAMES):
        for q in NAMES[i + 1:]:
            both = ImageChops.lighter(masks[p], masks[q])
            inter = ImageChops.darker(masks[p], masks[q])
            iou = inter.histogram()[255] / max(1, both.histogram()[255])
            d = mdiff(crops[p], crops[q]).point(lambda v: v)
            dm = ImageChops.darker(d, both)
            tot = sum(v * c for v, c in enumerate(dm.histogram())) / max(1, both.histogram()[255])
            print("pair", p, q, "iou %.3f meandiff %.1f" % (iou, tot))


def magenta(img):  # missing-texture magenta below the sky band
    ip = img.load()
    return sum(1 for y in range(img.height // 4, img.height) for x in range(img.width)
               if ip[x, y][0] > 200 and ip[x, y][2] > 200 and ip[x, y][1] < 70)


def piece_mask(a, e):
    """The item in A against the same scene E on a flat light floor: item pixels differ by > 10 and are not the soft
    shadow (a uniform darkening of the floor: all channel ratios within 0.1 of each other, between 0.45 and 1)."""
    W, H = a.size
    pa, pe = a.load(), e.load()
    m = Image.new("L", a.size, 0)
    pm = m.load()
    for y in range(H // 4, H):
        for x in range(W):
            p, q = pa[x, y], pe[x, y]
            if max(abs(p[i] - q[i]) for i in range(3)) <= 10:
                continue
            r = [p[i] / max(1, q[i]) for i in range(3)]
            if 0.45 <= sum(r) / 3 <= 1.0 and max(r) - min(r) <= 0.1:
                continue
            pm[x, y] = 255
    return m.filter(ImageFilter.MedianFilter(3))


def pair(raw, sa, sb, empty):  # mean per-pixel max_rgb difference of two stacks over the union of their pieces
    op = lambda n: Image.open("%s/%s.png" % (raw, n)).convert("RGB")
    a, b, e = op(sa), op(sb), op(empty)
    u = ImageChops.lighter(piece_mask(a, e), piece_mask(b, e))
    d = ImageChops.darker(mdiff(a, b), u)
    print("pairdiff %.1f" % (sum(v * c for v, c in enumerate(d.histogram())) / max(1, u.histogram()[255])))


def piece(raw, shot, empty):
    a = Image.open("%s/%s.png" % (raw, shot)).convert("RGB")
    e = Image.open("%s/%s.png" % (raw, empty)).convert("RGB")
    W, H = a.size
    m = piece_mask(a, e)
    bb = m.getbbox()
    print("magenta", magenta(a))
    if not bb:
        print("piece area 0 bbox 0 0 fill 0 ratio 0 spread 0 sat 0 mean 0,0,0 box 0,0,0,0")
        return
    area = m.histogram()[255]
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    spread, sat, mean = stats(a.crop(bb), m.crop(bb))
    print("piece area", area, "bbox", w, h, "fill %.3f" % (area / (w * h)), "ratio %.2f" % (w / h),
          "spread %.4f sat %.3f" % (spread, sat), "mean %d,%d,%d" % tuple(mean), "box", ",".join(map(str, bb)))


def zoom(raw, out, shots):  # the chosen pieces side by side, 4x
    boxes = []
    for sh in shots:
        n, box = sh.split(":")
        boxes.append((Image.open("%s/%s.png" % (raw, n)).convert("RGB"), tuple(int(v) for v in box.split(","))))
    pad = 8
    crops = [im.crop((b[0] - pad, b[1] - pad, b[2] + pad, b[3] + pad)) for im, b in boxes]
    strip = Image.new("RGB", (sum(c.width for c in crops), max(c.height for c in crops)), (0, 0, 0))
    x = 0
    for c in crops:
        strip.paste(c, (x, 0)); x += c.width
    s = max(1, min(6, 1500 // strip.width))
    strip.resize((strip.width * s, strip.height * s), Image.NEAREST).save(out)


if sys.argv[1] == "slots":
    slots(sys.argv[2], sys.argv[3])
elif sys.argv[1] == "piece":
    piece(sys.argv[2], sys.argv[3], sys.argv[4])
elif sys.argv[1] == "pair":
    pair(sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5])
elif sys.argv[1] == "magenta":
    print("magenta", magenta(Image.open(sys.argv[2]).convert("RGB")))
else:
    zoom(sys.argv[2], sys.argv[3], sys.argv[4:])
