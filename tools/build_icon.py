"""Draws the app icons from the logo. Run: uv run --no-project --with pillow python tools/build_icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BIG = 1728  # drawn four times larger, then reduced for smooth edges


def back() -> Image.Image:
    image = Image.new("RGBA", (BIG, BIG), "#0c1020")
    ImageDraw.Draw(image).polygon([(0, BIG * 0.72), (BIG, BIG * 0.52), (BIG, BIG), (0, BIG)], fill="#e11d2e")
    return image


def front() -> Image.Image:
    image = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(str(ROOT / "assets/fonts/BlackOpsOne-Regular.ttf"), 620)
    centre = (BIG / 2, BIG * 0.5)
    for radius in (150, 270, 390):
        box = [centre[0] - radius, centre[1] - radius, centre[0] + radius, centre[1] + radius]
        draw.arc(box, 222, 318, fill="#38bdf8", width=66)
    width = draw.textlength("WF", font=font)
    left = (BIG - width) / 2
    draw.text((left, BIG * 0.42), "WF", font=font, fill="#0c1020", stroke_width=52, stroke_fill="#0c1020")
    draw.text((left, BIG * 0.42), "W", font=font, fill="white")
    draw.text((left + draw.textlength("W", font=font), BIG * 0.42), "F", font=font, fill="#ffd21f")
    return image


out = ROOT / "assets/brand"
back().resize((432, 432), Image.LANCZOS).save(out / "icon_back.png")
front().resize((432, 432), Image.LANCZOS).save(out / "icon_front.png")
whole = Image.alpha_composite(back(), front()).crop((250, 250, BIG - 250, BIG - 250))
whole.resize((192, 192), Image.LANCZOS).save(out / "icon_192.png")
whole.resize((256, 256), Image.LANCZOS).save(out / "icon.png")
