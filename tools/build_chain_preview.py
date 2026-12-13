"""Review compiled cutouts and timed Lua poses. Bloom is approximated without a game renderer."""
from __future__ import annotations
from functools import lru_cache
import math
import zipfile

from PIL import Image, ImageDraw, ImageFont, ImageChops

from build_chain_arc import DEST, GLOW, ROOT
from native_animation import NativeAnimation, read_animation, read_build, texture
from run_tests import runtime

OUT = ROOT / "outputs/spell_fx/chain"
OUT.mkdir(parents=True, exist_ok=True)
LUA = runtime()
FRAME = LUA.eval('require("nw/chain_visual").frame')
PITCH = math.radians(35)
S = 3
ORDER = ["scorch","echo","seam","arc","hook","filament","fleck","shock","glow","sparks"]
INK = "#23172e"


class ChainBank(NativeAnimation):
    def __init__(self):
        with zipfile.ZipFile(DEST) as source:
            self.clips = read_animation(source.read("anim.bin"))
            self.build = read_build(source.read("build.bin"))
            self.atlases = [texture(source.read(k), unpremultiply=True) for k in self.build["atlases"]]
        self.glow = texture(GLOW.read_bytes(), unpremultiply=True)
        self.cache = {}

    @lru_cache(maxsize=192)
    def pose(self, name, i):
        return self.render_frame(name, i)

    def draw(self, canvas, clip, pose, x, y, scale, brightness=1, alpha=1, kind=None):
        if kind == "glow":
            sprite, (ox, oy) = self.glow, (-256, -256)
        else:
            sprite, (ox, oy) = self.pose(clip, pose)
        sx, sy = S*scale, S*scale*(math.sin(PITCH) if kind == "scorch" else 1)
        size = max(1, round(sprite.width*sx)), max(1, round(sprite.height*sy))
        dst = (round(x*S+ox*sx), round(y*S+oy*sy))
        sprite = sprite.resize(size, Image.Resampling.LANCZOS)
        sprite = Image.merge("RGBA", [c.point(lambda k: round(k*m))
                                     for c, m in zip(sprite.split(), (brightness,)*3+(alpha,))])
        if kind == "glow":
            # Add the premultiplied colour to the background; no post-process.
            layer = Image.new("RGB", size)
            layer.paste(sprite, (0, 0), sprite)
            region = canvas.crop((dst[0], dst[1], dst[0]+size[0], dst[1]+size[1]))
            canvas.paste(ImageChops.add(region, layer), dst)
        else:
            canvas.paste(sprite, dst, sprite)


bank = ChainBank()


def label(draw, xy, text, colour="#f2eaff", size=12):
    font = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", size*S)
    draw.text(tuple(a*S for a in xy), text, fill=colour, font=font)


def demo(t, snow=False, scale=1, dark=False):
    width, height = 820, 238
    image = Image.new("RGB", (width*S, height*S), "#dfdfda" if snow else "#877f50")
    draw = ImageDraw.Draw(image, "RGBA")
    # Coordinates are (screen-right, floor depth, world height), in world units.
    points = [(-7., 0., .75), (-3.44, -2.05, .75), (.47, .57, .75),
              (3.05, -2.33, 1.25), (6.75, .88, .75)]
    if snow:
        points = [(-7., 0., .75), (-3.5, -2., .75), (1.56, 1.22, .05),
                  (2.47, -2.72, .75), (6.75, .88, .75)]
    ppu = 47
    def project(x, y, z):
        return width/2+ppu*z, 167+ppu*(math.sin(PITCH)*x-math.cos(PITCH)*y)
    def ellipse(x, y, rx, ry, colour):
        draw.ellipse(tuple(round(a*S) for a in (x-rx, y-ry, x+rx, y+ry)), fill=colour)
    pen = "#443f4a" if snow else "#4f482e"
    for i in range(21):
        x, y = 37*i+25, 148-((i*341)%97)
        draw.line((S*x, S*y, S*(x+8), S*(y-2)), fill=pen+"40", width=2)
        draw.line((S*(x+4), S*y, S*(x+5), S*(y-5)), fill=pen+"40", width=2)
    for index, (z, x, y) in enumerate(points):
        if snow and index == 2:
            continue
        px, py = project(x, y, z)
        gx, gy = project(x, 0, z)
        ellipse(gx, gy, 17, 4, pen+"55")
        draw.line((gx*S, gy*S, px*S, py*S), fill=pen+"bd", width=S*2)
        ellipse(px, py, 13, 13, pen+"70")
        ellipse(px, py, 9, 9, pen+"a0")
        label(draw, (gx-3, gy+5), str(index), pen, 12)
    jobs = []
    for i in range(4):
        z, x, y = points[i]
        tz, tx, ty = points[i+1]
        s = dict(x=x, y=y, z=z, dx=tx-x, dy=ty-y, dz=tz-z, hop=i+1, size=scale,
                 hit=not snow or i != 1, backfire=snow and i == 2)
        FRAME(LUA.table_from(s), t-.15*i, 0., PITCH, lambda *args:jobs.append(args))
    for _, kind, clip, pose, x, y, z, k, brightness, alpha, _ in sorted(
            jobs, key=lambda j: ORDER.index(j[1])):
        if alpha > .001 and not dark:
            bank.draw(image, clip, pose, *project(x, y, z), k*ppu/150, brightness, alpha, kind)
    label(draw, (12, 9), ("Snow:  hit  /  miss  /  wet return  /  hit" if snow else
                         "Grass: hit  /  hit   /  hit         /  hit")+f"       {t:0.3f} s", pen, 13)
    return image.resize((width, height), Image.Resampling.LANCZOS)


def sheet():
    img = Image.new("RGB", (950*S, 700*S), "#292330")
    d = ImageDraw.Draw(img, "RGBA")
    label(d, (27, 14), "CHAIN  /  ARC + TRACE                            30 Hz     256 directions", size=16)
    for index, name in enumerate(("Standard", "Strong", "Fork", "Trace", "Wet return")):
        y = 104 + index*119
        label(d, (15, y-4), name)
        bank.draw(img, "arc_0", index, 296, y, .76)
        bank.draw(img, "arc_0", index+5, 632, y, .76)
    for index, clip in enumerate(("shock", "shock", "glow", "sparks", "scorch")):
        bank.draw(img, clip, 1 if index == 1 else 0, 866, 104+index*119, .35, kind=clip)
    return img.resize((950,700), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    sheet().save(OUT/"poses.png")
    frames = []
    for frame in range(43):
        pair = Image.new("RGB", (820, 478), INK)
        pair.paste(demo(frame/30), (0,0))
        pair.paste(demo(frame/30, True), (0,240))
        frames.append(pair)
    for key, speed in (("chain", 1), ("slow", 4)):
        durations = [10*(round((i+1)*100*speed/30)-round(i*100*speed/30)) for i in range(len(frames))]
        frames[0].save(OUT/(key+".gif"), save_all=True, append_images=frames[1:],
                       duration=durations, loop=0, disposal=2)
    review = Image.new("RGB", (820, 5*240), INK)
    for i, f in enumerate((2, 6, 11, 15, 21)):
        review.paste(demo(f/30, i in (1,2)), (0,i*240))
    review.save(OUT/"sequence.png")
    print("Chain review rendered from runtime BILD, ANIM and Lua at", OUT)
