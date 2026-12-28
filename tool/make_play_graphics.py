# Writes the Google Play icon (512) and feature graphic (1024x500) for both
# locales. Run: python3 tool/make_play_graphics.py (needs Pillow; set
# ROBOTO_DIR to the Flutter SDK material_fonts folder).
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import random
import os
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
F=os.environ.get('ROBOTO_DIR', os.path.expanduser('~')+'/flutter/bin/cache/artifacts/material_fonts/')
icon=Image.open(root+'assets/branding/app_icon.png').convert('RGBA')
tags={'en-US':'Eat. Grow. Dodge.','es-ES':'Come. Crece. Esquiva.'}
for loc,tag in tags.items():
    d=root+f'android/fastlane/metadata/android/{loc}/images/'
    icon.resize((512,512),Image.LANCZOS).convert('RGB').save(d+'icon.png')
    W,H=1024,500
    im=Image.new('RGB',(W,H))
    px=ImageDraw.Draw(im)
    for y in range(H):
        t=y/H
        c=tuple(int(a+(b-a)*t) for a,b in zip((0x0F,0x4A,0x6E),(0x04,0x18,0x2C)))
        px.line([(0,y),(W,y)],fill=c)
    ov=Image.new('RGBA',(W,H),(0,0,0,0)); o=ImageDraw.Draw(ov)
    random.seed(4)
    for _ in range(40):
        x,y,r=random.randint(0,W),random.randint(0,H),random.randint(3,14)
        o.ellipse([x-r,y-r,x+r,y+r],outline=(255,255,255,70),width=2)
    for i in range(5):
        x=120+i*190
        o.polygon([(x,0),(x+70,0),(x+220,H),(x+150,H)],fill=(255,255,255,12))
    im=Image.alpha_composite(im.convert('RGBA'),ov)
    ic=icon.resize((330,330),Image.LANCZOS)
    mask=Image.new('L',(330,330),0); ImageDraw.Draw(mask).rounded_rectangle([0,0,329,329],radius=72,fill=255)
    sh=Image.new('RGBA',(W,H),(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle([70,95,400,425],radius=72,fill=(0,0,0,120))
    im=Image.alpha_composite(im,sh.filter(ImageFilter.GaussianBlur(14)))
    im.paste(ic,(60,85),mask)
    dr=ImageDraw.Draw(im)
    big=ImageFont.truetype(F+'Roboto-Black.ttf',150)
    small=ImageFont.truetype(F+'Roboto-Bold.ttf',46)
    dr.text((450,110),'REEFY',font=big,fill=(255,200,61))
    dr.text((456,300),tag,font=small,fill=(244,241,234))
    im.convert('RGB').save(d+'featureGraphic.png')
