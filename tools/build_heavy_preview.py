"""Render the compiled heavy-orb poses at the nominal 150 drawing units/metre."""
from __future__ import annotations

import zipfile
from functools import lru_cache

from PIL import Image, ImageDraw

from build_heavy_orb import BANK, OUTPUT, ROOT
from native_animation import NativeAnimation, read_animation, read_build, texture


class Orb(NativeAnimation):
    def __init__(self):
        with zipfile.ZipFile(ROOT / "mod/anim" / (BANK+".zip")) as source:
            self.clips = read_animation(source.read("anim.bin"))
            self.build = read_build(source.read("build.bin"))
            self.atlases = [texture(source.read(k),unpremultiply=True) for k in self.build["atlases"]]
        self.cache = {}

    @lru_cache(maxsize=256)
    def pose(self, name, i):
        return self.render_frame(name, i)

    def draw(self, canvas, name, i, x, y, zoom=1, tint=None, stretch=1):
        sprite, (ox,oy) = self.pose(name, i)
        size = max(1, round(sprite.width*zoom)), max(1, round(sprite.height*zoom*stretch))
        if sprite.size != size:
            sprite = sprite.resize(size, Image.Resampling.LANCZOS)
        if tint:
            sprite = Image.merge("RGBA", [c.point(lambda k: int(k*f)) for c,f in zip(sprite.split(),tint)])
        canvas.alpha_composite(sprite,(round(x+ox*zoom),round(y+oy*zoom*stretch)))


def sheet(orb):
    canvas = Image.new("RGBA",(960,642),"#be9d69")
    draw = ImageDraw.Draw(canvas)
    for row in range(3):
        y = 107+row*214
        draw.rectangle((437,y-107,959,y-36),fill="#c09862")
        draw.rectangle((437,y-36,959,y+34),fill="#c3ced4")
        draw.rectangle((437,y+34,959,y+106),fill="#3f3b47")
        name = "fly"+str(row+1)
        draw.text((7,y-87),name,fill="#352631")
        for i,n in enumerate((0,8)):
            orb.draw(canvas,name,n,128+i*200,y)
        for j in range(3):
            for i in range(7):
                orb.draw(canvas,name,i*5,474+i*75,y+(j-1)*71,46/150)
    canvas.save(OUTPUT/"plates.png")


if __name__ == "__main__":
    sheet(Orb())
