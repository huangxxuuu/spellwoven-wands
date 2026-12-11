"""Build real-size spell sprites and animation clips; artwork is independent of card icons."""
import math
from xml.etree import ElementTree as E
from PIL import Image,ImageOps,ImageDraw,ImageFilter
from build_art_assets import ROOT,ORIGINALS,frame,compile_bank
from pathlib import Path
src=ROOT/'assets_src/spell_revision'
bank='nw_spell_world'
build=E.Element('Build',name=bank); animations=E.Element('Anims'); images={}
def symbol(key,im):
    images[key]=im
    frame(build,key,key,im.size)
def tile(key,w,h,source=None):
    im=Image.open(source or src/(key+'.png')).convert('RGBA')
    return ImageOps.contain(im.crop(im.getchannel('A').point(lambda a:255 if a>14 else 0).getbbox()),(w,h),Image.Resampling.LANCZOS)
def clip(name,poses,fps=24):
    a=E.SubElement(animations,'anim',name=name,root=bank,framerate=str(fps))
    for pose in poses:
        f=E.SubElement(a,'frame',x='0',y='-100',w='1024',h='1024')
        corners=[]
        for layer,(key,x,y,theta,sx,sy) in enumerate(pose):
            c,s=math.cos(theta),math.sin(theta)
            w,h=images[key].size
            for px in (-w/2,w/2):
                for py in (-h/2,h/2):
                    corners.append((x+c*sx*px-s*sy*py,y+s*sx*px+c*sy*py))
            E.SubElement(f,'element',name=key,frame='0',layername=key,z_index=str(layer),m_a=str(c*sx),m_b=str(s*sx),m_c=str(-s*sy),m_d=str(c*sy),m_tx=str(x),m_ty=str(y))
        xs,ys=zip(*corners)
        f.attrib.update(x=str((min(xs)+max(xs))/2),y=str((min(ys)+max(ys))/2),
                        w=str(max(xs)-min(xs)+2),h=str(max(ys)-min(ys)+2))
# The generic direction clips expose the body symbol for sprite overrides.
symbol('body',tile('gust',118,84))
for n in range(32):
    clip('dir_'+str(n),[[('body',0,0,n*math.tau/32,1,1)]])
# Axe grip is the pivot. Fit the farthest painted point to the gameplay reach.
axe=tile('axe',190,190,ORIGINALS/'axe.png').rotate(-28,Image.Resampling.BICUBIC,expand=True)
axe=axe.crop(axe.getbbox())
symbol('axe_whirl',axe)
w,h=axe.size
px,py=w*.08,h*.58
radius=max(math.hypot(x-px,y-py) for x in (0,w) for y in (0,h))
scale=1.15*150/radius
poses=[]
for i in range(13):
    a=-math.pi+i*math.tau/12
    ox,oy=(w/2-px)*scale,(h/2-py)*scale
    poses.append([('axe_whirl',math.cos(a)*ox-math.sin(a)*oy,math.sin(a)*ox+math.cos(a)*oy,a,scale,scale)])
clip('axe_whirl',poses,fps=31)
# The pair of mouth fangs belongs on the upper side.
symbol('body_shieldofterror',tile('shieldofterror',140,140,ORIGINALS/'edge_shieldofterror.png').rotate(180))
clip('shieldofterror_standing',[[('body_shieldofterror',0,0,0,1,1)]])
symbol('body_lighter',tile('lighter',85,100,ORIGINALS/'edge_lighter.png'))
clip('lighter_spin',[[('body_lighter',0,0,i*math.tau/16,1,1)] for i in range(16)],fps=32)
# Spin around the midpoint between the curved blade and the lower grip,
# offset from the cutout's rectangular center. 12 frames at 30 fps = 2.5 turns/s.
symbol('scythe',tile('scythe',128,128,ORIGINALS/'edge_voidcloth_scythe.png'))
sw,sh=images['scythe'].size
ox,oy=.07*sw,-.08*sh
poses=[]
for i in range(12):
    a=i*math.tau/12
    poses.append([('scythe',math.cos(a)*ox-math.sin(a)*oy,math.sin(a)*ox+math.cos(a)*oy,a,1,1)])
clip('scythe_spin',poses,fps=30)
wet=Image.new('RGBA',(600,600));d=ImageDraw.Draw(wet)
for j in range(16):
    a=j*2.399;cx=300+math.cos(a)*(100+j*5);cy=300+math.sin(a)*(100+j*5)
    d.ellipse((cx-70,cy-45,cx+70,cy+45),fill=(68,96,104,45))
wet=wet.filter(ImageFilter.GaussianBlur(8));symbol('wet_patch',wet)
clip('wet_patch',[[('wet_patch',0,0,0,1,1)]])
compile_bank(bank,build,animations,images,Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools"))
