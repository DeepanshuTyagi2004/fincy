#!/usr/bin/env python3
"""Pixel diff of two PNGs, or of two directories (files of the same name).

usage: pixdiff.py A.png B.png [--box x,y,w,h ...]
       pixdiff.py DIR_A DIR_B [--box x,y,w,h ...]

Prints "identical" and exits 0 when no pixel differs outside the given boxes (still pixels, 2x scale).
Otherwise prints the differing pixel count and bounding box (x,y,w,h) and exits 1.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw


def diff(a, b, boxes):
    ia, ib = Image.open(a).convert("RGB"), Image.open(b).convert("RGB")
    if ia.size != ib.size:
        return f"size differs {ia.size} vs {ib.size}"
    d = ImageChops.difference(ia, ib).convert("L").point(lambda v: 255 if v else 0)
    draw = ImageDraw.Draw(d)
    for x, y, w, h in boxes:
        draw.rectangle([x, y, x + w - 1, y + h - 1], fill=0)
    bb = d.getbbox()
    if not bb:
        return None
    n = sum(1 for v in d.getdata() if v)
    return f"{n} px differ, bbox x,y,w,h = {bb[0]},{bb[1]},{bb[2] - bb[0]},{bb[3] - bb[1]}"


def main(argv):
    boxes, paths, i = [], [], 0
    while i < len(argv):
        if argv[i] == "--box":
            boxes.append(tuple(int(v) for v in argv[i + 1].split(",")))
            i += 2
        else:
            paths.append(argv[i])
            i += 1
    if len(paths) != 2:
        print(__doc__)
        return 2
    a, b = paths
    if os.path.isdir(a) and os.path.isdir(b):
        pairs = [(n, os.path.join(a, n), os.path.join(b, n)) for n in sorted(os.listdir(a)) if n.endswith(".png")]
    else:
        pairs = [(os.path.basename(a), a, b)]
    bad = 0
    for name, pa, pb in pairs:
        r = diff(pa, pb, boxes) if os.path.exists(pb) else "missing in second"
        print(f"{name}: {r or 'identical'}")
        bad += r is not None
    print(f"{len(pairs)} compared, {bad} differ")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
