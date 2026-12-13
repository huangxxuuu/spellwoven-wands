"""Shared cuts for the approved December seven. Preserve the soft fringe of each island."""
from PIL import Image, ImageFilter


def islands(images, parts, sources):
    for parent, (prefix, count) in sources.items():
        source = images[parent]
        alpha = source.getchannel("A")
        pixels = {(i % source.width, i // source.width)
                  for i, a in enumerate(alpha.getdata()) if a >= 24}
        groups = []
        while pixels:
            group = [pixels.pop()]
            for x, y in group:
                for i in range(x-1, x+2):
                    for j in range(y-1, y+2):
                        if (i, j) in pixels:
                            group.append((i, j))
                            pixels.remove((i, j))
            groups.append(group)
        groups.sort(key=lambda g: (-len(g), min(g)))
        for n, group in enumerate(groups[:count], 1):
            key = prefix + str(n)
            mask = Image.new("L", source.size)
            for xy in group:
                mask.putpixel(xy, 255)
            x, y, r, b = mask.getbbox()
            box = x-8, y-8, r+8, b+8
            piece = source.crop(box)
            matte = mask.crop(box).filter(ImageFilter.MaxFilter(17))
            images[key] = Image.composite(piece, Image.new("RGBA", piece.size), matte)
            parts[key] = dict(parent=parent, crop=box, ink=(8, 8, r-x+8, b-y+8),
                              pivot=(piece.width/2, piece.height/2))
