"""Pack the spark tail's existing first animation cell for the VFX emitter."""
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CONVERTER = Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools/tools/bin/TextureConverter.exe")


def build():
    source = ROOT / "docs/previews/spark-six/tail-3x48.png"
    output = ROOT / "outputs/legacy_fx/nw_spark_vfx_tail.tex"
    output.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(source) as strip, TemporaryDirectory() as temp:
        # Keep the source pixels centered in a power-of-two texture.
        texture = Image.new("RGBA", (64, 32))
        texture.paste(strip.crop((0, 0, 48, 24)), (8, 4))
        png = Path(temp) / "nw_spark_vfx_tail.png"
        texture.save(png)
        subprocess.run([str(CONVERTER), "--swizzle", "--format", "bc3", "--platform",
                        "opengl", "--premultiply", "-i", str(png), "-o", str(output)], check=True)


if __name__ == "__main__":
    build()
