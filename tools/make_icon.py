# Composes the launcher icon from shots/icon_car.png (see tests/icon_render.tscn)
from PIL import Image,ImageDraw,ImageFilter
import numpy as np
S=1024
c=Image.open('shots/icon_car.png').convert('RGBA');bb=c.getbbox();print(c.size,bb);c=c.crop(bb)
y=np.linspace(0,1,S)[:,None,None];a=np.array([18,20,66]);b=np.array([235,92,60]);m=np.array([110,40,120])
g=np.where(y<.45,a+(m-a)*(y/.45),m+(b-m)*np.clip((y-.45)/.22,0,1));bg=Image.fromarray(np.broadcast_to(g,(S,S,3)).astype('uint8')).convert('RGBA')
d=ImageDraw.Draw(bg);d.rectangle([0,660,S,S],fill=(20,18,34,255))
gl=Image.new('RGBA',(S,S));e=ImageDraw.Draw(gl)
for x,w in((60,26),(150,14),(860,14),(930,26)): e.polygon([(512+(x-512)*2.2,S),(512+(x-512)*2.2+w*5,S),(512+(x-512)*.25+3,660),(512+(x-512)*.25,660)],fill=(255,176,0,255))
bg=Image.alpha_composite(bg,gl.filter(ImageFilter.GaussianBlur(14)));bg=Image.alpha_composite(bg,gl)
def car(w,base):
    k=c.resize((w,int(c.height*w/c.width)));o=Image.new('RGBA',(S,S));o.paste(k,((S-w)//2,base-k.height),k);return o
bg.resize((432,432)).save('assets/icon/bg_432.png');car(660,720).resize((432,432)).save('assets/icon/fg_432.png')
full=Image.alpha_composite(bg,car(960,790));full.resize((512,512)).save('assets/icon/icon.png');full.resize((192,192)).save('assets/icon/icon_192.png')
