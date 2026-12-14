#!/usr/bin/env python3
"""Regenerates every launcher icon from assets/images/logo.jpeg.

Run from the app/ folder after replacing the logo (ideally 1024×1024 or
larger):  python3 tool/generate_icons.py      (requires Pillow)
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = Image.open(ROOT / "assets/images/logo.jpeg").convert("RGB")
BACKGROUND = SOURCE.getpixel((4, 4))  # the logo's own navy


def square(size: int, padding: float = 0.0) -> Image.Image:
    """The logo at `size` px, optionally inset on its background colour."""
    inner = round(size * (1 - 2 * padding))
    canvas = Image.new("RGB", (size, size), BACKGROUND)
    canvas.paste(SOURCE.resize((inner, inner), Image.LANCZOS), ((size - inner) // 2,) * 2)
    return canvas


def save(image: Image.Image, relative: str) -> None:
    path = ROOT / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


# Web / PWA
save(square(32), "web/favicon.png")
for size in (192, 512):
    save(square(size), f"web/icons/Icon-{size}.png")
    save(square(size, 0.1), f"web/icons/Icon-maskable-{size}.png")

# Android
for density, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    save(square(size), f"android/app/src/main/res/mipmap-{density}/ic_launcher.png")

# iOS (sizes come from the asset catalogue itself)
ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
for entry in json.loads((ios / "Contents.json").read_text())["images"]:
    points = float(entry["size"].split("x")[0])
    scale = int(entry["scale"].rstrip("x"))
    save(square(round(points * scale)), str((ios / entry["filename"]).relative_to(ROOT)))

# macOS
for size in (16, 32, 64, 128, 256, 512, 1024):
    save(square(size), f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{size}.png")

# Windows
square(256).save(
    ROOT / "windows/runner/resources/app_icon.ico",
    sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
)

print("Icons regenerated from", SOURCE.size, "source.")
