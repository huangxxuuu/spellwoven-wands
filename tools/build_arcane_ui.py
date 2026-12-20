"""Export the approved v2 vector layers into one DST UI atlas."""
from io import BytesIO
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET
from zipfile import ZipFile, ZipInfo

from PIL import Image
import resvg_py


ROOT = Path(__file__).resolve().parents[1]
DRAWINGS = ROOT / "assets_src/ui/talents_20261216"
DEST = ROOT / "mod/images"
PNG = ROOT / "assets_src/ui/arcane_ui/nw_arcane_ui.png"
PARTS = ROOT / "outputs/arcane_ui/nw_arcane_ui_png.zip"
CONVERTER = Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools/tools/bin/TextureConverter.exe")
SVG = "http://www.w3.org/2000/svg"
ET.register_namespace("", SVG)
ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")


def drawing(name):
    return ET.parse(DRAWINGS / f"{name}-v2.svg").getroot()


def group(root, origin):
    # The design exports identify groups by their local coordinate origin.
    return root.find(f".//{{*}}g[@transform='translate({origin})']")


def render(root, layers, box, size):
    svg = ET.Element(f"{{{SVG}}}svg", width=str(size[0]), height=str(size[1]),
                     viewBox=" ".join(map(str, box)), preserveAspectRatio="none")
    svg.append(root.find("{*}defs"))
    svg.extend(layers)
    data = resvg_py.svg_to_bytes(svg_string=ET.tostring(svg, encoding="unicode"))
    return Image.open(BytesIO(data)).convert("RGBA")


def build():
    sheet = Image.new("RGBA", (1024, 1024))
    parts = {}
    atlas = ET.Element("Atlas")
    ET.SubElement(atlas, "Texture", filename="nw_arcane_ui.tex")
    entries = ET.SubElement(atlas, "Elements")

    def region(name, x, y, w, h):
        ET.SubElement(entries, "Element", name=name + ".tex",
                      u1=str(x / sheet.width), u2=str((x + w) / sheet.width),
                      v1=str(1 - (y + h) / sheet.height), v2=str(1 - y / sheet.height))

    def export(name, pos, root, layers, box, size=None, edge=None, compact=False):
        px, py = pos
        x, y, w, h = box
        width, height = size or (w, h)
        # Keep complete, uncut frames in the hand-off pack, even when the
        # runtime atlas only stores a short sample of the stretchable area.
        parts[name] = render(root, layers, box, (w, h) if edge else (width, height))
        if not compact:
            icon = parts[name]
            if icon.size != (width, height):
                icon = render(root, layers, box, (width, height))
            sheet.paste(icon, pos)
        if not edge:
            region(name, px, py, width, height)
            return
        # Only the two flat-colour trays can discard their long uniform spans.
        # The wood rails and gradients keep their original continuous grain.
        xs = (0, edge, width - edge, width)
        ys = (0, edge, height - edge, height)
        for row, dy in enumerate(ys[:-1]):
            for col, dx in enumerate(xs[:-1]):
                sw, sh = xs[col + 1] - dx, ys[row + 1] - dy
                if compact:
                    sx = w - edge if col == 2 else dx
                    sy = h - edge if row == 2 else dy
                    cropped = render(root, layers, (x + sx, y + sy, sw, sh), (sw, sh))
                    sheet.paste(cropped, (px + dx, py + dy))
                region(f"{name}_{row + 1}_{col + 1}", px + dx, py + dy, sw, sh)

    panel = drawing("01-loadout")
    buttons = drawing("02-discovery")
    journal = drawing("03-journal")
    hud = drawing("04-entries")
    outer = list(panel).index(panel.find("./{*}polygon[@fill='url(#woodFrameV)']"))
    title = list(panel).index(panel.find("./{*}polygon[@fill='url(#headerBar)']"))
    export("modal", (8, 8), panel, panel[outer:title], (100, 42, 1080, 636), (1008, 594), edge=60)
    export("wand", (8, 612), hud, group(hud, "88, 92")[1:5], (-2, -2, 420, 152), edge=20)
    export("inset", (440, 612), panel, group(panel, "148, 190")[:3],
           (-2, -2, 988, 212), (100, 100), edge=38, compact=True)
    export("trim", (552, 612), panel, group(panel, "784, 410")[:6],
           (-2, -2, 352, 212), (68, 68), edge=22, compact=True)
    export("banner", (632, 612), panel, group(panel, "158, 65"), (-28, -12, 58, 87))
    export("bookmark", (702, 612), panel, group(panel, "1098, 666"), (-19, -10, 40, 51))
    export("close", (754, 612), panel, group(panel, "1110, 80"), (-2, -2, 38, 38), (48, 48))
    guide = group(hud, "20, 18")
    export("book", (814, 612), hud, guide[2:3], (10, 9, 16, 13), (48, 39))
    export("slot", (874, 612), hud, group(hud, "24, 56")[:2], (-1, -1, 86, 76), (64, 64))
    arrow = group(journal, "870, 0").find("{*}path")
    export("right", (948, 612), journal, [arrow], (83, 10, 22, 22), (32, 32))
    mirror = ET.Element(f"{{{SVG}}}g", transform="translate(188 0) scale(-1 1)")
    mirror.append(arrow)
    export("left", (984, 612), journal, [mirror], (83, 10, 22, 22), (32, 32))
    strip = group(panel, "148, 138")
    export("diamond", (952, 664), panel, strip[1:2], (16, 13, 12, 14), (24, 28))
    export("crimson", (552, 716), panel, group(panel, "-44, 74")[:3], (-2, -2, 92, 34))
    export("badge", (656, 716), hud, group(hud, "402, 21")[:2], (-2, -2, 112, 38))
    mana = group(hud, "22, -9")
    export("mana_trough", (780, 716), hud, mana[:2], (-2, -2, 140, 22))
    export("mana_fill", (780, 750), hud, mana[2:4], (4, 4, 104, 10))
    parts["guide"] = render(hud, guide[:2], (-2, -2, 76, 34), (76, 34))
    export("header", (8, 776), panel, panel[title:title + 3], (123, 64, 1034, 66), (1008, 64))
    export("strip", (8, 852), panel, strip[:1], (-1, -1, 986, 42))
    export("gold", (8, 906), buttons, group(buttons, "46, 292")[:3], (-2, -2, 208, 50))
    export("wood", (228, 906), buttons, group(buttons, "52, 288")[:2], (-2, -2, 196, 50))
    export("tab_on", (436, 906), panel, group(panel, "362, 74")[:4], (-2, -2, 158, 58))
    export("tab_off", (606, 906), panel, group(panel, "694, 78")[:2], (-2, -2, 148, 51))

    with TemporaryDirectory() as temp:
        runtime = Path(temp) / "nw_arcane_ui.png"
        sheet.save(runtime)
        subprocess.run([str(CONVERTER), "--swizzle", "--format", "bc3", "--platform", "opengl",
                        "--premultiply", "-i", str(runtime), "-o", str(DEST / "nw_arcane_ui.tex")], check=True)
    ET.indent(atlas)
    ET.ElementTree(atlas).write(DEST / "nw_arcane_ui.xml", encoding="utf-8", xml_declaration=True)

    # The review SVG still samples the original v2 button from the design sheet.
    sheet.paste(parts["guide"], (932, 716))
    PNG.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PNG)
    PARTS.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(PARTS, "w") as archive:
        for name, part in parts.items():
            stream = BytesIO()
            part.save(stream, format="png")
            archive.writestr(ZipInfo(name + ".png"), stream.getvalue())


if __name__ == "__main__":
    build()
