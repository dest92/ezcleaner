"""Packs the design's texture PNGs into zlib-compressed 8-bit alpha masks and draws the icons.

Usage: python assets/pack.py <folder with bar, chip, grime, splat, stamp and wear .png>

Only alpha is kept: the app tints each mask when it uploads it. Sizes must match
the table in app/main.blood. The hatch and the tab mark are drawn here because vector strokes
make the software rasterizer compile, and keep, two more pipelines.
"""
import sys
import zlib
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SIZES = {  # width, height in pixels: one pixel per point, except the small ones at 2x
    "bar": (400, 36),
    "chip": (96, 52),
    "grime": (560, 700),
    "splat": (620, 460),
    "stamp": (960, 104),
    "wear": (1120, 220),
}


def drawn(size: tuple[int, int], polygons: list[list[tuple[float, float]]]) -> Image.Image:
    """Polygons in mask pixels, smoothed by drawing them eight times larger."""
    big = Image.new("L", (size[0] * 8, size[1] * 8))
    for points in polygons:
        ImageDraw.Draw(big).polygon([(x * 8, y * 8) for x, y in points], fill=255)
    return big.resize(size, Image.BOX)


def hatch(w: int = 392, h: int = 28) -> Image.Image:
    """Lines 1 pt thick every 5 pt at 45 degrees, at 2x."""
    step, thick = 10 * 2**0.5, 2 * 2**0.5
    lines = [i * step for i in range(int((w + h) / step) + 1)]
    return drawn((w, h), [[(x, 0), (x + thick, 0), (x + thick - h, h), (x - h, h)] for x in lines])


def mark(w: int = 150, h: int = 6) -> Image.Image:
    """The brush stroke under the selected tab, from the design's clip path."""
    path = [(0, 20), (30, 0), (62, 25), (100, 0), (98, 80), (60, 100), (34, 75), (2, 100)]
    return drawn((w, h), [[(x * w / 100, y * h / 100) for x, y in path]])


def icon(size: int, source: Path, fonts: Path) -> Image.Image:
    """The torn block of ink with an E, on nothing."""
    stamp = Image.open(source / "stamp.png").getchannel("A")
    block = stamp.crop((0, 0, 200, 104)).resize((size, size), Image.LANCZOS)
    red = Image.new("RGBA", (size, size), (0xE8, 0x30, 0x4A, 0))
    red.putalpha(block.point(lambda a: min(255, a * 2)))
    font = ImageFont.truetype(str(fonts / "Anton-Regular.ttf"), round(size * 0.72))
    ImageDraw.Draw(red).text((size / 2, size * 0.5), "E", (9, 9, 9, 255), font, anchor="mm")
    return red


def main() -> None:
    source, target = Path(sys.argv[1]), Path(__file__).parent / "tex"
    target.mkdir(exist_ok=True)
    for name, size in SIZES.items():
        alpha = Image.open(source / f"{name}.png").getchannel("A").resize(size, Image.LANCZOS)
        save(target / f"{name}.z", alpha)
    save(target / "hatch.z", hatch())
    save(target / "mark.z", mark())
    for size in (16, 48):
        icon(size, source, target.parent / "fonts").save(target.parent / f"icon-{size}.png", optimize=True)


def save(path: Path, alpha: Image.Image) -> None:
    packed = zlib.compress(alpha.tobytes(), 9)
    path.write_bytes(packed)
    print(path.name, *alpha.size, len(packed))


if __name__ == "__main__":
    main()
