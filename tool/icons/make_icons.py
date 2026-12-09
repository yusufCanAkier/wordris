#!/usr/bin/env python3
"""Draws the app icon, the launch image and the web icons: a letter tile of
the game on its background colour.

Run from the repository root (needs Python 3 and Pillow):

    python3 tool/icons/make_icons.py

The images are committed; this only needs to run when the letter, the colours
or the tile change. The sizes are those the Xcode asset catalogue, the launch
storyboard and web/manifest.json already name.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]

LETTER = "L"
FONT = ROOT / "assets/fonts/Poppins-Bold.ttf"

# The colours of the game: the page background, a tile's face, its lower edge
# and its letter (lib/app/theme.dart).
BACKGROUND = (23, 26, 51)
FACE = (255, 241, 208)
EDGE = (217, 191, 134)
INK = (42, 45, 69)

# The tile in its own square of 600 units: the face sits on an edge that
# shows below it.
TILE = 600
DEPTH = 44
RADIUS = 116
CAP_HEIGHT = 256

# Drawn larger and scaled down, so curves come out smooth at every size.
OVERSAMPLE = 4


def tile(size: int) -> Image.Image:
    """The tile alone on a transparent square of [size] pixels."""
    scale = OVERSAMPLE * size / TILE
    side = OVERSAMPLE * size
    image = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    face_bottom = side - DEPTH * scale
    draw.rounded_rectangle(
        (0, DEPTH * scale, side - 1, side - 1), RADIUS * scale, fill=EDGE
    )
    draw.rounded_rectangle((0, 0, side - 1, face_bottom - 1), RADIUS * scale, fill=FACE)

    # Poppins capitals are 0.698 em tall.
    font = ImageFont.truetype(str(FONT), round(CAP_HEIGHT * scale / 0.698))
    left, top, right, bottom = font.getbbox(LETTER)
    draw.text(
        (side / 2 - (left + right) / 2, face_bottom / 2 - (top + bottom) / 2),
        LETTER,
        font=font,
        fill=INK,
    )
    return image.resize((size, size), Image.LANCZOS)


def icon(size: int) -> Image.Image:
    """The tile on the background colour, opaque, as the App Store wants it.

    The tile stays inside the middle four fifths, so the same picture can be
    cut to a circle as a maskable web icon.
    """
    image = Image.new("RGB", (size, size), BACKGROUND)
    inner = round(size * TILE / 1024)
    piece = tile(inner)
    offset = (size - inner) // 2
    image.paste(piece, (offset, offset), piece)
    return image


def save(image: Image.Image, path: str) -> None:
    target = ROOT / path
    image.save(target, optimize=True)
    print(f"{path}: {image.width}x{image.height}")


def main() -> None:
    assets = "ios/Runner/Assets.xcassets"
    save(icon(1024), f"{assets}/AppIcon.appiconset/AppIcon-1024.png")
    for suffix, size in (("", 96), ("@2x", 192), ("@3x", 288)):
        save(tile(size), f"{assets}/LaunchImage.imageset/LaunchImage{suffix}.png")

    for size in (192, 512):
        save(icon(size), f"web/icons/Icon-{size}.png")
        save(icon(size), f"web/icons/Icon-maskable-{size}.png")
    save(tile(48), "web/favicon.png")


if __name__ == "__main__":
    main()
