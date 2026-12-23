#!/bin/sh
# usage: tests/look.sh  -> /tmp/look.png contact sheet
timeout 400 xvfb-run -a -s "-screen 0 1600x720x24" godot --rendering-method ${1:-mobile} --resolution 1280x576 res://tests/look.tscn --fixed-fps 20 2>&1 | grep -iE "error|warn|at:" | grep -viE "alsa|audio|leak|resources still|object.cpp|resource.cpp"
python3 -I - <<'P'
from PIL import Image
im=Image.new('RGB',(1920,870))
for j,n in enumerate(['menu','intro','s600','s1500','s2700']):
    im.paste(Image.open(f'shots/look_{n}.png').convert('RGB').resize((960,432)) if j<2 else Image.open(f'shots/look_{n}.png').convert('RGB').resize((640,288)),((j%2)*960,0) if j<2 else ((j-2)*640,436))
im.save('/tmp/look.png')
P
