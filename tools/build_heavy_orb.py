"""Rig the heavy orb from independent inked shale plates, seams and a breathing core.

Original geometry is expressed in a 240-unit drawing centred at (120, 120).
No image files, legacy elemental-flight symbols or game textures are modified.
"""
from __future__ import annotations

import json
import math
import subprocess
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageDraw

from animation_atlas import validate_animation_archive
from build_art_assets import ROOT, frame
from build_elemental_flight import MOD_TOOLS

BANK = "nw_heavy_orb"
SOURCE = ROOT / "assets_src/projectiles/heavy_orb"
OUTPUT = ROOT / "outputs/spell_fx/heavy"
FPS, PERIOD, UNIT = 30, 36, .82
INK = "#100d16"


class Plane:
    """Supersample hard ink edges. Coordinates are shared across all the plates."""

    def __init__(self, width=240):
        self.size = width
        self.image = Image.new("RGBA", (width * 3, width * 3))
        self.draw = ImageDraw.Draw(self.image)

    @staticmethod
    def path(points):
        return [(round(x*3), round(y*3)) for x, y in points]

    def fill(self, colour, *points):
        self.draw.polygon(self.path(points), fill=colour)

    def pen(self, colour, width, *points):
        self.draw.line(self.path(points), fill=colour, width=round(width*3), joint="curve")

    def taper(self, colour, width, *points):
        for i, ((x, y), (xx, yy)) in enumerate(zip(points, points[1:])):
            scale = width / (2 * math.hypot(xx-x, yy-y))
            dx, dy = (yy-y)*scale, (x-xx)*scale
            a, b = 1 - i/(len(points)-1), 1 - (i+1)/(len(points)-1)
            self.fill(colour, (x-dx*a,y-dy*a), (x+dx*a,y+dy*a), (xx+dx*b,yy+dy*b), (xx-dx*b,yy-dy*b))

    def output(self):
        return self.image.resize((self.size, self.size), Image.Resampling.LANCZOS)


# Paths run from each outside nick to the inner opening. Neighbours share a
# fracture, including the bends where a pressure crack reverses direction.
SEAMS = [
    [(26,85), (42,73), (64,74), (82,84), (96,85), (106,99), (121,107)],
    [(158,27), (158,40), (144,58), (138,66), (142,79), (152,96), (140,109)],
    [(215,97), (203,105), (187,98), (174,106), (161,104), (145,114)],
    [(191,182), (179,167), (166,160), (155,144), (143,138)],
    [(139,215), (143,202), (136,189), (147,169), (142,152), (134,141)],
    [(44,182), (63,171), (78,170), (82,152), (99,139), (116,139), (121,134)],
    [(22,132), (30,130), (46,140), (70,137), (86,126), (112,127)],
]
EDGES = [
    [(36,65), (53,47), (75,40), (99,24), (122,23), (126,20), (143,23)],
    [(164,39), (174,38), (192,48), (205,68), (206,79)],
    [(220,111), (215,124), (214,143), (206,155), (206,161)],
    [(175,195), (160,205), (149,204)],
    [(119,220), (95,215), (90,208), (74,205), (57,195)],
    [(39,175), (42,165), (33,163), (26,150)],
    [(18,120), (21,106), (28,98)],
]


def plate(index):
    s = Plane()
    ahead = (index+1) % len(SEAMS)
    boundary = SEAMS[index][:1] + EDGES[index] + SEAMS[ahead] + SEAMS[index][:0:-1]
    # Thickness on the shaded face is most visible next to the core.
    s.fill("#211926", *boundary)
    s.pen(INK, 5, *boundary, boundary[0])
    faces = [
        [
            ("#574953", [(30,79),(40,64),(56,49),(76,43),(99,26),(142,25),(155,28),(152,37),(133,60),(115,73),(108,85),(76,78),(60,70),(43,70)]),
            ("#796766", [(47,60),(99,27),(122,26),(127,23),(149,28),(132,40),(126,52),(98,49),(86,57),(72,57),(59,69)]),
            ("#a0887a", [(67,49),(101,28),(125,26),(111,32),(116,34),(96,40),(90,38)]),
            ("#443641", [(64,71),(84,55),(106,50),(125,55),(135,62),(111,73),(105,84),(83,77)]),
            ("#625157", [(76,68),(92,55),(101,53),(119,56),(98,70),(90,70),(85,74)]),
            (INK, [(53,72),(64,61),(80,55),(68,62),(59,73),(72,75),(91,82),(65,77)]),
            ("#43313d", [(110,94),(120,82),(135,70),(139,83),(147,95),(139,104),(125,100)]),
            ("#a56984", [(112,95),(126,102),(140,106),(126,105)]),
        ],
        [
            ("#473943", [(158,42),(165,42),(174,41),(192,51),(202,69),(201,84),(212,96),(203,101),(188,94),(175,99),(158,98),(146,78),(143,66)]),
            ("#615056", [(146,65),(160,47),(173,43),(176,63),(187,70),(187,83),(174,93),(154,89)]),
            ("#87746b", [(169,43),(187,49),(194,60),(198,71),(185,64),(174,52)]),
            ("#342432", [(159,45),(173,57),(181,74),(203,84),(186,81),(173,69)]),
            ("#bf7994", [(147,86),(155,97),(173,100),(181,97),(174,103),(156,101)]),
        ],
        [
            ("#453640", [(148,116),(162,107),(175,110),(189,102),(203,111),(212,123),(211,141),(202,158),(190,177),(180,163),(167,156),(156,140),(150,137)]),
            ("#675455", [(175,110),(189,102),(200,111),(204,124),(197,138),(193,158),(179,162),(171,153),(181,144),(180,125)]),
            ("#332731", [(156,122),(171,111),(179,123),(176,142),(165,152),(158,138)]),
            ("#9b7972", [(177,111),(189,104),(193,109),(184,110),(180,114),(184,129)]),
            ("#b47090", [(151,118),(158,114),(154,124),(157,139),(151,135)]),
        ],
        [
            ("#3f313a", [(140,191),(150,169),(146,155),(144,142),(155,149),(163,163),(178,170),(188,181),(173,192),(158,202),(149,201)]),
            ("#614c4d", [(146,151),(153,151),(162,164),(175,170),(163,181),(150,185),(150,169)]),
            ("#967578", [(145,147),(154,151),(163,165),(175,169),(159,166),(150,155)]),
            (INK, [(144,186),(157,184),(167,179),(155,188),(146,190)]),
        ],
        [
            ("#483942", [(48,182),(62,175),(80,172),(85,154),(101,143),(115,143),(122,137),(132,145),(141,156),(144,167),(133,187),(138,201),(120,214),(99,209),(93,202),(75,201)]),
            ("#302532", [(48,182),(70,175),(83,185),(100,189),(121,194),(134,188),(137,204),(121,214),(95,210),(89,202),(73,200)]),
            ("#654f50", [(83,172),(88,155),(100,146),(115,146),(122,141),(132,148),(139,157),(142,165),(121,159),(112,168),(96,175)]),
            ("#89686b", [(86,163),(98,148),(115,147),(105,154),(96,154),(86,168)]),
            ("#c37a97", [(95,146),(102,141),(117,142),(122,137),(132,145),(139,155),(126,146),(118,146),(105,144)]),
            (INK, [(73,173),(79,174),(85,184),(99,192),(85,188)]),
        ],
        [
            ("#382c38", [(27,135),(45,144),(70,141),(87,130),(111,130),(116,135),(98,135),(78,149),(74,166),(61,168),(45,175),(47,164),(35,160)]),
            ("#5e474f", [(36,145),(46,147),(65,145),(76,149),(70,157),(68,165),(52,163)]),
            ("#9d657e", [(69,141),(85,128),(108,129),(114,134),(95,131),(87,132)]),
        ],
        [
            ("#50414b", [(24,128),(22,116),(24,107),(32,98),(30,85),(44,76),(65,77),(80,87),(95,89),(103,101),(116,109),(110,123),(85,123),(68,132),(48,136),(31,126)]),
            ("#726061", [(33,97),(36,86),(48,79),(67,80),(83,90),(91,91),(75,98),(64,100),(48,110),(36,109)]),
            ("#40343d", [(25,124),(34,107),(47,102),(52,112),(54,125),(67,132),(46,135),(31,126)]),
            ("#8c746d", [(36,89),(48,79),(63,80),(55,83),(54,87),(44,89),(39,96)]),
            ("#302632", [(51,111),(71,99),(85,94),(78,114),(86,123),(69,131),(54,125)]),
            ("#665052", [(80,114),(86,94),(94,92),(103,104),(113,110),(108,118),(95,120)]),
            ("#be7797", [(92,124),(108,121),(116,110),(113,120),(109,125)]),
        ],
    ]
    for colour, points in faces[index]:
        s.fill(colour, *points)
    scratches = [
        [((72,45),(88,34),(101,31)),((65,68),(65,61),(79,51)),((100,53),(106,45),(112,42),(114,32)),((99,83),(118,70),(130,66)),((117,55),(120,58),(124,58),(131,67))],
        [((173,42),(173,58),(181,71),(201,78)),((188,96),(191,89),(193,86),(194,80))],
        [((170,110),(179,126),(177,142),(169,152)),((213,122),(202,119),(194,125))],
        [((162,201),(159,193),(165,187))],
        [((90,205),(85,194),(80,183),(78,174)),((95,182),(103,178),(107,169),(120,163)),((141,172),(134,168),(127,171))],
        [((37,163),(52,158),(55,153)),((78,149),(68,145),(54,145))],
        [((27,96),(36,104),(49,107),(59,100),(73,98),(84,93)),((62,132),(54,125),(51,112)),((79,117),(81,105),(85,97))],
    ]
    for stroke in scratches[index]:
        s.taper(INK, 2.7, *stroke)
    x,y,n,dx,dy = [(76,77,5,3,-7),(186,73,4,2,-7),(188,175,4,-6,-6),
                   (149,199,3,4,-8),(97,210,6,6,-11),(47,173,4,3,-5),(32,113,4,2,9)][index]
    for i in range(n):
        s.taper(INK, 1.9, (x+3*i,y+(i%2)), (x+3*i+dx,y+dy-(2*i)%5))
    return s.output()


def mantle(stage):
    s = Plane()
    s.fill("#201325", *(p for i in range(7) for p in [SEAMS[i][0], *EDGES[i]]))
    for i, path in enumerate(SEAMS):
        s.taper(["#5e325e","#743884","#773295"][stage], (6,10,15)[stage], *path[::-1])
        s.taper(["#a85b9c","#cc6bb6","#d678d7"][stage], (2,4,6)[stage], *path[::-1])
        if stage and i in (0,1,4,5):
            s.taper("#f8a7d7", 2+stage, *path[::-1][:4])
    return s.output()


def fissures(stage):
    """Only the exposed inner lip is luminous. Advance along unequal branches."""
    s = Plane()
    reach = [(3,0,0,0,0,3,0), (4,4,3,0,3,5,0), (6,6,5,3,4,6,4)][stage]
    for i, depth in enumerate(reach):
        if not depth:
            continue
        path = SEAMS[i][::-1][:depth]
        s.taper(("#723b82","#773c9f","#8148b8")[stage], (3,5,7)[stage], *path)
        s.taper(("#c26b9e","#e898c6","#f6b0da")[stage], (1,2.4,3.5)[stage], *path)
    if stage==2:
        s.taper("#95478e", 2.5, (82,84), (74,90), (71,97), (63,99))
        s.taper("#bc6da8", 2.8, (147,169), (139,166), (133,173))
        s.taper("#9d619b", 2.1, (187,98), (191,90), (194,87))
        s.taper("#844b90", 3.4, (82,152), (70,146), (63,145))
    return s.output()


def centre(star=False):
    s = Plane(96)
    for rad, colour in [(34,"#542641"),(30,"#853d75"),(24,"#b458a4"),(20,"#e786cc"),
                        (16,"#f9bbe1"),(12,"#ffe6f6"),(10,"#fffaff")]:
        s.fill(colour, *((48+math.cos(i*.3927)*rad*(1+.115*math.sin(i*22+rad)),
                          48+math.sin(i*.3927)*rad*(1+.10*math.cos(4*i-rad))) for i in range(16)))
    if star:
        for i in range(7):
            a = i*.8976 + .17
            r = 44 if i % 2 else 32
            s.taper("#fff0fd", 6, (48+6*math.cos(a),48+6*math.sin(a)),(48+r*math.cos(a),48+r*math.sin(a)))
    return s.output()


def chip(i):
    s = Plane(64)
    outline = [
        [(5,28),(22,10),(41,14),(59,34),(57,48),(35,55),(16,49)],
        [(9,40),(15,20),(32,8),(50,22),(53,41),(39,53),(20,50)],
        [(6,44),(11,33),(36,14),(57,18),(48,40),(26,51),(14,52)],
        [(13,22),(29,9),(47,14),(55,32),(45,51),(31,56),(15,47)],
    ][i]
    p0,p1,p2,p3,p4,p5,p6 = outline
    s.fill("#30232e", *outline)
    s.fill("#736062",p0,p1,p2,(41,30),(25,36))
    s.fill("#a48a7d",p0,p1,p2,(30,21))
    s.fill("#46373f",p2,p3,p4,(41,30))
    s.pen(INK,3,p0,(25,36),(41,30),p2)
    s.taper(INK,3,(25,36),p5)
    if i % 2:
        s.taper("#c476bf",5,p2,(41,30),(25,36))
    s.pen(INK,6,*outline,p0)
    return s.output()


def shock():
    s = Plane()
    for a, length, r, w, colour in [
        (.06,1.74,103,9,"#a35fca"),(1.94,2.04,108,6,"#9c50b6"),
        (4.16,2.10,105,7,"#c486cc"),(.8,1.13,87,3,"#e099c2"),
        (3.12,1.6,89,6,"#a75ec8"),(5.08,.72,94,4,"#fac9e7"),
        (1.61,.98,112,2,"#643468"),(5.81,.31,114,3,"#673172")]:
        pts = [(120+(r+1.15*math.sin(j*4))*math.cos(a+length*j/20),
                120+(r+1.65*math.cos(j*5))*math.sin(a+length*j/20)) for j in range(21)]
        s.taper(colour,w,*pts)
        if w > 6:
            s.taper("#fed0e7", 3, *pts[:12])
    return s.output()


def drawing():
    images = {f"plate_{n}": plate(n) for n in range(7)}
    images.update({f"mantle_{n}": mantle(n) for n in range(3)})
    images.update({f"seam_{n}": fissures(n) for n in range(3)})
    images.update({f"chip_{n}": chip(n) for n in range(4)})
    images.update(core=centre(), flash=centre(True), ring=shock())
    build, animations = ET.Element("Build", name=BANK), ET.Element("Anims")
    for key, im in list(images.items()):
        x,y,r,b = im.getchannel("A").getbbox()
        # Keep the shared origin in the build even for sparsely covered planes.
        images[key] = im.crop((x,y,r,b))
        frame(build,key,key,images[key].size,((x+r-im.width)/2,(y+b-im.height)/2))

    def clip(name):
        return ET.SubElement(animations,"anim",name=name,root=BANK,framerate=str(FPS))

    def pose(sequence):
        return ET.SubElement(sequence,"frame",x="0",y="0",w="400",h="400")

    def put(f,key,scale,angle=0,x=0,y=0,stretch=1):
        c,s = math.cos(angle),math.sin(angle)
        ET.SubElement(f,"element",name=key,frame="0",layername=key,z_index=str(len(f)),
                      m_a=str(c*scale),m_b=str(s*scale),m_c=str(-s*scale*stretch),
                      m_d=str(c*scale*stretch),m_tx=str(x),m_ty=str(y))

    def shell(f,stage,angle,pulse,scale=1):
        m = UNIT*scale
        put(f,f"seam_{stage}",m,angle)
        for i, normal in enumerate([-1.87,-.89,.23,.95,1.8,2.59,3.3]):
            lift = stage == 2 and i in (1,4)
            dist = (-2.4,.2,2.8)[stage] + pulse*(.35+.16*stage) + .5*math.sin(i*5+angle)
            if lift:
                dist += 6 + 1.2*pulse
            dx,dy = dist*math.cos(normal+angle),dist*math.sin(normal+angle)
            tilt = (.031 if i == 1 else -.026) if lift else 0
            put(f,f"plate_{i}",m,angle+math.sin(angle+i*4)*.005+tilt,dx*m,dy*m)
        put(f,"core",m*(.44,.63,.82)[stage]*(1+.10*pulse),
            -angle,9*m*math.cos(angle)-3*m*math.sin(angle),9*m*math.sin(angle)+3*m*math.cos(angle))
        put(f,f"mantle_{stage}",m*(.935 if stage==2 else .986),angle)

    for stage in range(3):
        seq = clip(f"fly{stage+1}")
        for n in range(PERIOD):
            angle = math.tau*n/PERIOD
            shell(pose(seq),stage,angle,math.sin(2*angle))
    seq = clip("impact")
    shell(pose(seq),2,0,-1,.82)
    put(pose(seq),"flash",.73)
    for i,scale in enumerate((2.29,2.65,1.61,.69)):
        put(pose(seq),"flash",scale,.1*i)
    seq = clip("ring")
    for n in range(11):
        put(pose(seq),"ring",.22+1.24*(1-(1-n/10)**2),n*.02)
    for i in range(4):
        seq = clip(f"rock{i+1}")
        for n in range(18):
            a = (1 if i%2 else -1)*math.tau*n/18
            put(pose(seq),f"chip_{i}",(.59,.39,.50,.33)[i],a,stretch=.78+.22*math.cos(2*a))
    return build, animations, images


def main():
    SOURCE.mkdir(exist_ok=True, parents=True)
    OUTPUT.mkdir(exist_ok=True, parents=True)
    build, anims, images = drawing()
    for name, im in images.items():
        im.save(SOURCE / f"{name}.png")
    for name, xml in (("build",build),("animation",anims)):
        ET.ElementTree(xml).write(SOURCE / f"{name}.xml",encoding="utf-8",xml_declaration=True)
    bundle = OUTPUT / (BANK+".zip")
    with zipfile.ZipFile(bundle,"w",zipfile.ZIP_DEFLATED) as z:
        for name in [f"{k}.png" for k in images] + ["build.xml","animation.xml"]:
            z.write(SOURCE / name,name)
    result = subprocess.run([str(MOD_TOOLS/"buildtools/windows/Python27/python.exe"),
                             str(MOD_TOOLS/"tools/scripts/buildanimation.py"),str(bundle),
                             "--outputdir",str(ROOT/"mod"),"--scale","1","--force"],
                            cwd=MOD_TOOLS,capture_output=True,timeout=90)
    (OUTPUT/"compile.log").write_bytes(result.stdout+result.stderr)
    result.check_returncode()
    archive = ROOT/"mod/anim"/(BANK+".zip")
    info = validate_animation_archive(archive)
    manifest = {"bank":BANK,"fps":FPS,"source":"tools/build_heavy_orb.py",
                "clips":{s.get("name"):len(s) for s in anims},"symbols":len(images),
                "atlas_count":info["atlas_count"],"units_per_world_unit":150,"canvas_units":240}
    (SOURCE/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n",encoding="utf-8")
    print(archive.name,archive.stat().st_size,manifest["clips"])


if __name__ == "__main__":
    main()
