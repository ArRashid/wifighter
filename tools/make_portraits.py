"""Cuts and outlines the photographs of tools/make_portraits.gd.
Usage: uv run --no-project --with pillow python -I tools/make_portraits.py <raw folder> assets/ui [fighter...]"""
import sys
from PIL import Image, ImageFilter
raw, out = sys.argv[1:3]
HEADS = {"modi": (211, 308, 491, 588), "gandhi": (199, 325, 479, 605),
         "rahul": (157, 268, 447, 558), "kejriwal": (205, 330, 495, 620), "mamata": (242, 372, 532, 662)}

def outlined(im, white, dark):
    pad = white + dark + 2
    big = Image.new("RGBA", (im.width + pad * 2, im.height + pad), (0, 0, 0, 0))
    big.paste(im, (pad, pad))
    a = big.getchannel("A").point(lambda v: 255 if v > 90 else 0)
    def grow(mask, r):
        for _ in range(r):
            mask = mask.filter(ImageFilter.MaxFilter(3))
        return mask.filter(ImageFilter.GaussianBlur(0.8))
    inner = grow(a, white); outer = grow(a, white + dark)
    res = Image.new("RGBA", big.size, (13, 10, 23, 0)); res.putalpha(outer)
    res.paste(Image.new("RGBA", big.size, (255, 255, 255, 255)), (0, 0), inner)
    res.alpha_composite(big)
    return res

for who in sys.argv[3:] or HEADS:
    for name, height, line in (("bust", 560, 3), ("full", 900, 3), ("win", 900, 3)):
        im = Image.open(f"{raw}/{who}_{name}.png").convert("RGBA")
        im = im.crop(im.getchannel("A").getbbox())
        im = im.resize((round(im.width * height / im.height), height), Image.LANCZOS)
        outlined(im, line, 4).save(f"{out}/{who}_{name}.webp", quality=90, method=6)
    Image.open(f"{raw}/{who}_bust.png").convert("RGBA").crop(HEADS[who]).resize((192, 192), Image.LANCZOS).save(f"{out}/{who}_face.webp", quality=92)
