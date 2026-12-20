"""Pack the guide's station illustrations, ground shadow and wand button."""
import subprocess
from xml.etree import ElementTree as ET

from PIL import Image, ImageOps

from build_arcane_ui import CONVERTER, DEST, ROOT, group, render


RUNTIME = ROOT / "assets_src/art_v1/runtime"
REVIEW = ROOT / "assets_src/ui/arcane_review_20261217"


def build():
    atlas = Image.new("RGBA", (512, 512))
    xml = ET.Element("Atlas")
    ET.SubElement(xml, "Texture", filename="nw_guide.tex")
    entries = ET.SubElement(xml, "Elements")

    def add(name, x, y, image):
        atlas.paste(image, (x, y))
        ET.SubElement(entries, "Element", name=name + ".tex",
                      u1=str(x / atlas.width), u2=str((x + image.width) / atlas.width),
                      v1=str(1 - (y + image.height) / atlas.height), v2=str(1 - y / atlas.height))

    settings = ET.parse(REVIEW / "settings-v3.svg").getroot()
    guide = group(group(settings, "0, 1440"), "192, 80")
    ground = group(guide, "0, 158").find("{*}ellipse")
    add("ground", 264, 264, render(settings, [ground], (220, 25, 88, 22), (88, 22)))
    wand = ET.parse(REVIEW / "wand-comparison.svg").getroot()
    manual = wand.find(".//{*}g[@id='new-guide']")
    add("guide", 368, 264, render(wand, manual[:3], (0, 0, 96, 38), (96, 38)))

    # Keep each station's full 256px cell and transparent padding.
    stations = [("nw_workbench", "workbench"), ("nw_engraver", "engraver"), ("nw_disassembler", "furnace")]
    for i, (name, file) in enumerate(stations):
        im = Image.open(RUNTIME / "nw_stations" / (file + ".png")).convert("RGBA")
        im = ImageOps.contain(im.crop(im.getchannel("A").getbbox()), (240, 240), Image.Resampling.LANCZOS)
        cell = Image.new("RGBA", (256, 256))
        cell.alpha_composite(im, ((256 - im.width) // 2, (256 - im.height) // 2))
        add(name, (i % 2) * 256, (i // 2) * 256, cell)

    png = RUNTIME / "nw_guide.png"
    atlas.save(png)
    ET.indent(xml)
    ET.ElementTree(xml).write(DEST / "nw_guide.xml", encoding="utf-8", xml_declaration=True)
    subprocess.run([str(CONVERTER), "--swizzle", "--format", "bc3", "--platform", "opengl",
                    "--premultiply", "-i", str(png), "-o", str(DEST / "nw_guide.tex")], check=True)


if __name__ == "__main__":
    build()
