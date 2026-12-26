"""Draws the logo and the app icons: a fist that sends out Wi-Fi waves.

Run: uv run --no-project --with pillow python tools/build_logo.py [folder for test pictures]
Needs Microsoft Edge or Chrome, which turns the drawing into pictures."""
import math, shutil, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets/brand"
BROWSERS = [shutil.which("msedge"), shutil.which("google-chrome"), shutil.which("chromium"),
            r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"]
INK, RED, YELLOW, BLUE = "#0a0d1c", "#e11d2e", "#ffd21f", "#38bdf8"


def burst(cx, cy, inner, outer, points, turn=0.0):
    out = []
    for k in range(points * 2):
        r = (outer if k % 4 == 0 else outer * 0.86) if k % 2 == 0 else inner
        a = math.pi * k / points + turn
        if math.cos(a) > 0.6:
            r = inner  # The waves are there.
        out.append(f"{cx + r * math.sin(a):.1f},{cy - r * math.cos(a):.1f}")
    return " ".join(out)


def arc(cx, cy, r, half):
    a = math.radians(half)
    return f"M{cx - r * math.sin(a):.1f} {cy - r * math.cos(a):.1f}A{r} {r} 0 0 1 {cx + r * math.sin(a):.1f} {cy - r * math.cos(a):.1f}"


# Four folded fingers seen from the front: x, top, width, bottom
FINGERS = [(-118, -62, 60, 44), (-59, -80, 62, 48), (2, -78, 62, 48), (63, -58, 56, 42)]
THUMB = "M112 26C124 58 112 92 74 102L-34 108C-66 108 -78 88 -70 68C-64 52 -46 46 -26 48L34 50C52 48 58 32 74 22C90 12 106 12 112 26Z"
HAND = "M-122 -20C-130 30 -120 74 -92 104C-80 118 -76 128 -76 150L84 150C84 128 92 112 106 92C122 66 122 20 116 -24Z"
CUFF = "M-88 142L96 142L104 196L-98 196Z"


def fist():
    """A fist that comes towards you; its middle is at 0, 0."""
    shapes = [f'<path d="{HAND}"/>', f'<path d="{CUFF}"/>', f'<path d="{THUMB}"/>']
    shapes += [f'<rect x="{x}" y="{t}" width="{w}" height="{b - t}" rx="24"/>' for x, t, w, b in FINGERS]
    parts = [f'<g fill="{INK}" stroke="{INK}" stroke-width="34" stroke-linejoin="round">{"".join(shapes)}</g>']
    parts.append(f'<path d="{HAND}" fill="url(#skin2)"/>')
    parts.append(f'<path d="{CUFF}" fill="{RED}"/><path d="M-91 158L99 158L101 172L-94 172Z" fill="#fff"/>')
    for x, t, w, b in FINGERS:
        parts.append(f'<rect x="{x}" y="{t}" width="{w}" height="{b - t}" rx="24" fill="url(#skin)" stroke="{INK}" stroke-width="9"/>')
        parts.append(f'<path d="M{x + 17} {t + 20}q{w / 2 - 17} -13 {w - 34} 0" fill="none" stroke="#fff6c9" stroke-width="8" stroke-linecap="round"/>')
        parts.append(f'<path d="M{x + 15} {t + 66}h{w - 30}" stroke="#b45309" stroke-width="7" stroke-linecap="round"/>')
    parts.append(f'<path d="{THUMB}" fill="url(#skin)" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>')
    parts.append('<path d="M-52 72C-46 62 -30 62 -18 63" fill="none" stroke="#fff6c9" stroke-width="8" stroke-linecap="round"/>')
    return "".join(parts)


def waves(cy):
    out = []
    for color, extra in ((INK, 30), (BLUE, 0)):
        for r in (196, 258, 320):
            out.append(f'<path d="{arc(0, cy, r, 43)}" fill="none" stroke="{color}" stroke-width="{38 + extra}" stroke-linecap="round"/>')
    for r in (196, 258, 320):
        out.append(f'<path d="{arc(0, cy, r + 8, 41)}" fill="none" stroke="#b9ecff" stroke-width="7" stroke-linecap="round"/>')
    return "".join(out)


DEFS = """<defs><linearGradient id="skin" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe45c"/><stop offset="1" stop-color="#ff9d1a"/></linearGradient>
<linearGradient id="skin2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb52a"/><stop offset="1" stop-color="#e07a0c"/></linearGradient>
<radialGradient id="hot"><stop offset="0" stop-color="#ff5a3c"/><stop offset="1" stop-color="#c3102a"/></radialGradient>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff07a"/><stop offset=".5" stop-color="#ffd21f"/><stop offset="1" stop-color="#ff9a14"/></linearGradient>
<linearGradient id="steel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#b9cdf0"/></linearGradient></defs>"""


def fist_and_waves():
    return waves(40) + f'<g transform="translate(0 62) rotate(-7) scale(1.42)">{fist()}</g>'


def emblem(star=True):
    back = ""
    if star:
        back = f'<polygon points="{burst(0, 40, 236, 352, 14, 0.1)}" fill="{INK}" stroke="{INK}" stroke-width="34" stroke-linejoin="round"/>' \
               f'<polygon points="{burst(0, 40, 236, 352, 14, 0.1)}" fill="url(#hot)" stroke="{YELLOW}" stroke-width="9" stroke-linejoin="round"/>'
    return back + fist_and_waves()


def word(x, y, size):
    both = [("Wi", "url(#steel)"), ("Fighter", "url(#gold)")]
    line = "".join(f'<tspan fill="{fill}">{text}</tspan>' for text, fill in both)
    plain = "WiFighter"
    at = f'x="{x}" y="{y}" font-family="Logo" font-size="{size}" text-anchor="middle" letter-spacing="-2"'
    return f'<g transform="skewX(-9)"><text {at} fill="{INK}" stroke="{INK}" stroke-width="{size * .27}" stroke-linejoin="round">{plain}</text>' \
           f'<text {at} transform="translate(0 {size * .055})" fill="{RED}" stroke="{RED}" stroke-width="{size * .1}" stroke-linejoin="round">{plain}</text>' \
           f'<text {at} fill="{INK}" stroke="{INK}" stroke-width="{size * .06}" stroke-linejoin="round">{plain}</text><text {at}>{line}</text></g>'


def picture(name, width, height, view, body):
    """`view`: left, top, width, height of the drawing."""
    font = (ROOT / "assets/fonts/BlackOpsOne-Regular.ttf").as_uri()
    page = f"""<!doctype html><style>@font-face{{font-family:Logo;src:url('{font}')}}*{{margin:0}}body{{overflow:hidden}}svg{{display:block}}</style>
<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="{' '.join(map(str, view))}">{DEFS}{body}</svg>"""
    browser = next((b for b in BROWSERS if b and Path(b).exists()), None)
    if browser is None:
        sys.exit("Edge or Chrome is needed to draw the logo.")
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        source, target = Path(folder) / "logo.html", Path(folder) / "logo.png"
        source.write_text(page, encoding="utf-8")
        subprocess.run([browser, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
                        "--default-background-color=00000000", f"--user-data-dir={folder}/profile", "--virtual-time-budget=2000",
                        f"--window-size={max(width, 600)},{height + 150}", f"--screenshot={target}", source.as_uri()], capture_output=True, timeout=60)
        image = Image.open(target).convert("RGBA").crop((0, 0, width, height))
    if name:
        image.save(OUT / name)
    return image


BACK = f'<rect x="-500" y="-500" width="1000" height="1000" fill="#111a3f"/>' + "".join(
    f'<polygon points="0,20 {900 * math.sin(a):.0f},{20 - 900 * math.cos(a):.0f} {900 * math.sin(a + .13):.0f},{20 - 900 * math.cos(a + .13):.0f}" fill="#1c2a63"/>'
    for a in [k * math.pi / 12 for k in range(24)])

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    picture("logo.png", 1200, 900, (-660, -345, 1320, 990), emblem() + word(64, 440, 226))
    picture("emblem.png", 512, 512, (-385, -345, 770, 770), emblem())
    # The outer third of an adaptive icon may be cut off by the phone.
    picture("icon_back.png", 432, 432, (-400, -400, 800, 800), BACK)
    picture("icon_front.png", 432, 432, (-560, -550, 1120, 1120), fist_and_waves())
    whole = picture("", 768, 768, (-375, -350, 750, 750), BACK + fist_and_waves())
    for name, size in (("icon.png", 256), ("icon_192.png", 192)):
        whole.resize((size, size), Image.LANCZOS).save(OUT / name)
