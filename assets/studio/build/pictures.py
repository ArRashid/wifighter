"""Puts the guest frames into one picture. python pictures.py <guests folder> <assets/studio folder>"""
import sys
from PIL import Image, ImageDraw

FRAMES, OUT = sys.argv[1:3]
sheet = Image.new("RGB", (2048, 1536))
for guest in range(6):
    for frame in range(10):
        cell = guest * 10 + frame
        sheet.paste(Image.open(f"{FRAMES}/guest_{guest}_{frame}.png").convert("RGB"), (cell % 8 * 256, cell // 8 * 192))
# The last cells: colour bars for a lost connection.
draw = ImageDraw.Draw(sheet)
for cell in range(60, 64):
    for k, color in enumerate(("#b0b0b0", "#a8a420", "#24a0a0", "#249a30", "#9a2c98", "#a82424", "#2430a0")):
        draw.rectangle((cell % 8 * 256 + k * 37, cell // 8 * 192, cell % 8 * 256 + k * 37 + 37, cell // 8 * 192 + 191), fill=color)
sheet.save(f"{OUT}/guests.png")
