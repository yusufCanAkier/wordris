#!/usr/bin/env python3
"""Draws the app icon, the launch image and the web icons: the two discs of
the game's mark, the indigo one and the coral one that lands beside it, on
the ground colour. No letter and no typeface: the mark is shapes only.

Run from the repository root (needs Python 3 and Pillow):

    python3 tool/icons/make_icons.py

The images are committed; this only needs to run when the mark or the colours
change. The sizes are those the Xcode asset catalogue, the launch storyboard
and web/manifest.json already name.
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]

# The colours of the game (WordrisColors in lib/app/theme.dart): the ground,
# a letter disc and its rim, the coral disc and its rim, the badge on a disc.
GROUND = (0xF6, 0xF1, 0xE6)
DISC = (0x2E, 0x3A, 0x8C)
DISC_EDGE = (0x1D, 0x26, 0x63)
CORAL = (0xF0, 0x62, 0x4D)
CORAL_EDGE = (0xC0, 0x40, 0x2D)
BADGE = (0xFF, 0xFF, 0xFF)

# The mark in its own box of MARK_WIDTH by MARK_HEIGHT units. A disc is a
# round face on a rim that shows below it, as on the board; the coral disc
# overlaps the indigo one and is set off from it by a ring of the ground.
FACE = 400
RIM = 44
STEP = 296
GAP = 30
MARK_WIDTH = FACE + STEP
MARK_HEIGHT = FACE + RIM

# The badge a disc carries at its lower right on the board, without a number.
BADGE_SIZE = 124
BADGE_RING = 20

# The mark fills this share of the icon's width: inside the middle four
# fifths, so the same picture can be cut to a circle as a maskable web icon.
MARK_SHARE = 0.72

# Drawn larger and scaled down, so curves come out smooth at every size.
OVERSAMPLE = 4


def _disc(draw: ImageDraw.ImageDraw, left: float, scale: float, face, rim) -> None:
    """A disc whose face starts [left] units from the left of the mark."""

    def box(x0, y0, x1, y1):
        return (x0 * scale, y0 * scale, x1 * scale - 1, y1 * scale - 1)

    draw.rounded_rectangle(
        box(left, 0, left + FACE, FACE + RIM), FACE / 2 * scale, fill=rim
    )
    draw.ellipse(box(left, 0, left + FACE, FACE), fill=face)


def _badge(draw: ImageDraw.ImageDraw, left: float, scale: float, rim) -> None:
    """The badge of the disc whose face starts [left] units from the left."""
    centre_x = left + FACE - BADGE_SIZE / 2 - 4
    centre_y = FACE - BADGE_SIZE / 2 + 10
    for radius, colour in (
        (BADGE_SIZE / 2, rim),
        (BADGE_SIZE / 2 - BADGE_RING, BADGE),
    ):
        draw.ellipse(
            (
                (centre_x - radius) * scale,
                (centre_y - radius) * scale,
                (centre_x + radius) * scale - 1,
                (centre_y + radius) * scale - 1,
            ),
            fill=colour,
        )


def mark(width: int, ground=None) -> Image.Image:
    """The two discs alone, [width] pixels wide.

    Without a [ground] the picture is transparent around the discs and
    between them; with one it is opaque.
    """
    scale = OVERSAMPLE * width / MARK_WIDTH
    size = (OVERSAMPLE * width, round(MARK_HEIGHT * scale))
    image = Image.new("RGBA", size, (0, 0, 0, 0) if ground is None else (*ground, 255))
    draw = ImageDraw.Draw(image)
    _disc(draw, 0, scale, DISC, DISC_EDGE)

    # The ring between the discs: the coral disc's outline, grown by GAP,
    # in the ground colour, or cut out of the picture when there is none.
    ring = Image.new("L", size, 0)
    ImageDraw.Draw(ring).rounded_rectangle(
        (
            (STEP - GAP) * scale,
            -GAP * scale,
            (STEP + FACE + GAP) * scale - 1,
            (FACE + RIM + GAP) * scale - 1,
        ),
        (FACE / 2 + GAP) * scale,
        fill=255,
    )
    fill = (0, 0, 0, 0) if ground is None else (*ground, 255)
    image.paste(Image.new("RGBA", size, fill), (0, 0), ring)

    draw = ImageDraw.Draw(image)
    _disc(draw, STEP, scale, CORAL, CORAL_EDGE)
    _badge(draw, STEP, scale, CORAL_EDGE)
    return image.resize(
        (width, round(width * MARK_HEIGHT / MARK_WIDTH)), Image.LANCZOS
    )


def icon(size: int) -> Image.Image:
    """The mark on the ground colour, opaque, as the App Store wants it."""
    image = Image.new("RGB", (size, size), GROUND)
    piece = mark(round(size * MARK_SHARE), GROUND)
    image.paste(
        piece, ((size - piece.width) // 2, (size - piece.height) // 2), piece
    )
    return image


def launch(height: int) -> Image.Image:
    """The mark on a transparent square [height] pixels high, for the launch
    screen, which paints the ground colour itself."""
    image = Image.new("RGBA", (height, height), (0, 0, 0, 0))
    piece = mark(height)
    image.paste(piece, (0, (height - piece.height) // 2), piece)
    return image


def save(image: Image.Image, path: str) -> None:
    target = ROOT / path
    image.save(target, optimize=True)
    print(f"{path}: {image.width}x{image.height}")


def main() -> None:
    assets = "ios/Runner/Assets.xcassets"
    save(icon(1024), f"{assets}/AppIcon.appiconset/AppIcon-1024.png")
    for suffix, size in (("", 96), ("@2x", 192), ("@3x", 288)):
        save(launch(size), f"{assets}/LaunchImage.imageset/LaunchImage{suffix}.png")

    for size in (192, 512):
        save(icon(size), f"web/icons/Icon-{size}.png")
        save(icon(size), f"web/icons/Icon-maskable-{size}.png")
    save(launch(48), "web/favicon.png")


if __name__ == "__main__":
    main()
