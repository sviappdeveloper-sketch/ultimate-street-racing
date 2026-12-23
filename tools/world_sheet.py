#!/usr/bin/env python3
"""Contact sheet of tests/world_tour renders: world_sheet.py out.png dir id [id ...]"""
import sys, glob, os
from PIL import Image, ImageDraw

out, src, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
rows = [sorted(glob.glob(os.path.join(src, i + "_[0-9].png"))) for i in ids]
cols = max(len(r) for r in rows)
sheet = Image.new("RGB", (cols * 482, len(rows) * 218), (255, 255, 255))
for y, (name, files) in enumerate(zip(ids, rows)):
    for x, f in enumerate(files):
        sheet.paste(Image.open(f), (x * 482, y * 218))
    d = ImageDraw.Draw(sheet)
    d.rectangle([0, y * 218, 7 * len(name) + 8, y * 218 + 13], fill=(0, 0, 0))
    d.text((3, y * 218 + 1), name, fill=(255, 255, 0))
sheet.save(out)
