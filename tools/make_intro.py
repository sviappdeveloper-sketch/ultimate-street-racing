import sys
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGB'); W = im.size[0]
c = int(W * 0.035); art = im.crop((c, c, W - c, W - c)).resize((720, 720), Image.LANCZOS)
BG = (5, 6, 13)
S = (1560, 720)
# the art on the right, melting into the night on the left and a little at the right edge
mask = Image.new('L', (720, 720), 255); d = ImageDraw.Draw(mask)
for x in range(720):
    a = 1.0
    if x < 300: a = (x / 300) ** 1.6
    if x > 690: a = min(a, (720 - x) / 30)
    d.line([(x, 0), (x, 719)], fill=int(255 * a))
lay = Image.new('RGBA', S, (0, 0, 0, 0))
artA = art.convert('RGBA'); artA.putalpha(mask)
lay.alpha_composite(artA, (S[0] - 720, 0))
# a soft glow of the art's colours spread to the left, so the empty side is not flat black
glow = art.resize((360, 360)).filter(ImageFilter.GaussianBlur(40)).resize((900, 720))
g = Image.new('RGBA', S, (0, 0, 0, 0)); gA = glow.convert('RGBA'); gm = Image.new('L', (900, 720), 0); gd = ImageDraw.Draw(gm)
for x in range(900): gd.line([(x, 0), (x, 719)], fill=int(70 * (x / 900) ** 1.3))
gA.putalpha(gm); g.alpha_composite(gA, (S[0] - 720 - 900 + 300, 0))
full = Image.alpha_composite(g, lay)
full.save(f'{out}/intro_art.png')
splash = Image.new('RGBA', S, BG + (255,)); splash.alpha_composite(full); splash.convert('RGB').save(f'{out}/splash.png')
