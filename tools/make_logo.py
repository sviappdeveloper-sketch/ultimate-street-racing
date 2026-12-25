import sys
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGB')
W = im.size[0]
# cut away the black rounded corners of the source: crop 4% and re-mask
c = int(W*0.035); sq = im.crop((c, c, W-c, W-c)).resize((1024,1024), Image.LANCZOS)
def rounded(img, r):
    m = Image.new('L', img.size, 0); ImageDraw.Draw(m).rounded_rectangle([0,0,img.size[0]-1,img.size[1]-1], r, fill=255)
    o = img.convert('RGBA'); o.putalpha(m); return o
# legacy icons: full bleed square (launcher masks them)
sq.resize((512,512), Image.LANCZOS).save(f'{out}/icon.png')
sq.resize((192,192), Image.LANCZOS).save(f'{out}/icon_192.png')
# adaptive: blurred dark background + whole logo inside the 66% safe zone
bg = sq.resize((432,432), Image.LANCZOS).filter(ImageFilter.GaussianBlur(18))
bg = Image.blend(bg, Image.new('RGB', bg.size, (8,10,24)), 0.35); bg.save(f'{out}/bg_432.png')
fg = Image.new("RGBA", (432,432), (0,0,0,0)); s = 292
fg.alpha_composite(rounded(sq.resize((s,s), Image.LANCZOS), 8), ((432-s)//2, (432-s)//2)); fg.save(f'{out}/fg_432.png')
# menu badge and splash
rounded(sq.resize((360,360), Image.LANCZOS), 54).save(f'{out}/../ui/usr_logo.png')
spl = Image.new('RGB', (1280,720), (5,6,13)); s2 = 560
spl.paste(rounded(sq.resize((s2,s2), Image.LANCZOS), 80), ((1280-s2)//2, (720-s2)//2), rounded(sq.resize((s2,s2), Image.LANCZOS), 80))
spl.save(f'{out}/../ui/splash.png')
