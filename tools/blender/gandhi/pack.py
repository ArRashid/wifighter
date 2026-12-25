"""Small copies of the finished pictures for the game file. python pack.py"""
import os
from PIL import Image
TEX = os.environ.get("GANDHI_WORK", os.path.abspath(__file__ + "/../../../../art_source/work/gandhi").replace("\\", "/")) + "/build/tex/"
for stem in ("skin_head", "skin_body", "cloth"):
    for kind, quality in (("albedo", 92), ("normal", 94), ("orm", 88)):
        img = Image.open(f"{TEX}{stem}_{kind}.png").convert("RGB")
        if kind == "orm" and img.width > 1024:
            img = img.resize((1024, 1024), Image.LANCZOS)
        img.save(f"{TEX}{stem}_{kind}.jpg", quality=quality, subsampling=0 if kind == "normal" else 2)
