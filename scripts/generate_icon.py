#!/usr/bin/env python3
"""Generates the NoMask AI app icon: NM letters on a dark lime field."""
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "NoMaskAI", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-1024.png")
S = 1024

img = Image.new("RGB", (S, S), (13, 13, 13))
overlay = Image.new("RGBA", (S, S), (0, 0, 0, 0))
g = ImageDraw.Draw(overlay)
# soft lime glow behind the letters
g.ellipse([S * 0.12, S * 0.16, S * 0.88, S * 0.90], fill=(216, 250, 90, 48))
overlay = overlay.filter(ImageFilter.GaussianBlur(80))
img = img.convert("RGBA")
img.alpha_composite(overlay)
d = ImageDraw.Draw(img)

font = None
for path, size in [
    ("/System/Library/Fonts/Supplemental/Arial Bold.ttf", int(S * 0.38)),
    ("/System/Library/Fonts/Supplemental/Arial Black.ttf", int(S * 0.36)),
    ("/System/Library/Fonts/Helvetica.ttc", int(S * 0.40)),
    ("/Library/Fonts/Arial Bold.ttf", int(S * 0.38)),
    ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", int(S * 0.38)),
]:
    if os.path.exists(path):
        try:
            font = ImageFont.truetype(path, size=size, index=0)
            break
        except Exception:
            continue
if font is None:
    font = ImageFont.load_default()

text = "NM"
bbox = d.textbbox((0, 0), text, font=font)
tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
# visually center, nudging up slightly because of glyph metrics
x = (S - tw) / 2 - bbox[0]
y = (S - th) / 2 - bbox[1] - S * 0.03
# subtle letter shadow
d.text((x, y + S * 0.012), text, font=font, fill=(0, 0, 0, 180))
d.text((x, y), text, font=font, fill=(216, 250, 90, 255))

img = img.convert("RGB")
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, "PNG")
print("wrote", OUT)
