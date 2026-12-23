"""Stitch shots into one contact sheet: car_sheet.py out.png a b c d"""
import sys
from PIL import Image
ims = [Image.open(f"shots/car_{n}.png").convert("RGB") for n in sys.argv[2:]]
w, h = ims[0].size
s = Image.new("RGB", (w * 2, h * ((len(ims) + 1) // 2)))
for i, im in enumerate(ims):
    s.paste(im, ((i % 2) * w, (i // 2) * h))
s.save(sys.argv[1])
