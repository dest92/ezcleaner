"""Packs the design's texture PNGs into zlib-compressed 8-bit alpha masks.

Usage: python assets/pack.py <folder with bar, chip, grime, splat, stamp and wear .png>

Only alpha is kept: the app tints each mask when it uploads it. Sizes must match
the table in app/look.blood.
"""
import sys
import zlib
from pathlib import Path

from PIL import Image

SIZES = {  # width, height in pixels: one pixel per point, except the small ones at 2x
    "bar": (400, 36),
    "chip": (96, 52),
    "grime": (560, 700),
    "splat": (620, 460),
    "stamp": (960, 104),
    "wear": (1120, 220),
}


def linear(srgb: float) -> float:
    return srgb / 12.92 if srgb <= 0.04045 else ((srgb + 0.055) / 1.055) ** 2.4


INK, PAPER, DUST = 0xE3 / 255, 0x09 / 255, 0x48 / 255


def grime_opacity(alpha: int) -> int:
    """Opacity of DUST that looks in linear light, over the background, as `alpha` of INK in sRGB.

    DUST is the brightest shade the design's grime reaches, so all 256 steps are used.
    """
    seen = linear(PAPER + (INK - PAPER) * alpha / 255)
    return min(255, round(255 * (seen - linear(PAPER)) / (linear(DUST) - linear(PAPER))))


def main() -> None:
    source, target = Path(sys.argv[1]), Path(__file__).parent / "tex"
    target.mkdir(exist_ok=True)
    for name, size in SIZES.items():
        alpha = Image.open(source / f"{name}.png").getchannel("A").resize(size, Image.LANCZOS)
        if name == "grime":  # the only mask that is mostly translucent
            alpha = alpha.point([grime_opacity(a) for a in range(256)])
        packed = zlib.compress(alpha.tobytes(), 9)
        (target / f"{name}.z").write_bytes(packed)
        print(name, *size, len(packed))


if __name__ == "__main__":
    main()
