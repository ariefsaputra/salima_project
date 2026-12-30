"""Membuat ikon aplikasi Android dari assets/images/salima_symbol.png.

Jalankan dari folder mobile: python3 tool/build_launcher_icons.py
Memerlukan Pillow dan NumPy.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

RES = Path("android/app/src/main/res")
BACKGROUND = (247, 245, 238)  # AppColors.warmIvory, sama dengan colors.xml
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def load_symbol():
    pixels = np.array(Image.open("assets/images/salima_symbol.png").convert("RGBA"))
    pixels[pixels[..., 3] < 60] = 0  # noda nyaris transparan di sekitar logo
    image = Image.fromarray(pixels)
    return image.crop(image.getbbox())


def silhouette(symbol):
    """Bagian berwarna saja, untuk ikon bertema di Android 13 ke atas."""
    pixels = np.array(symbol).astype(float)
    rgb = pixels[..., :3]
    red, green, blue = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # Isi logo berwarna krem (merah >= hijau); lengkungnya hijau, bintangnya emas.
    colored = np.maximum((green - red - 2) / 8, (red - blue - 60) / 20)
    alpha = np.clip(colored, 0, 1) * pixels[..., 3]
    result = np.zeros(pixels.shape, dtype=np.uint8)
    result[..., 3] = alpha.astype(np.uint8)
    return Image.fromarray(result)


def centered(symbol, size, height):
    scale = height / symbol.height
    logo = symbol.resize((round(symbol.width * scale), round(height)), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size))
    canvas.alpha_composite(logo, ((size - logo.width) // 2, (size - logo.height) // 2))
    return canvas


def legacy(symbol, size):
    """Ikon utuh untuk Android 7, yang belum mengenal ikon adaptif."""
    big = size * 4
    canvas = Image.new("RGBA", (big, big))
    ImageDraw.Draw(canvas).rounded_rectangle(
        (big * 0.04, big * 0.04, big * 0.96, big * 0.96), big * 0.2, fill=BACKGROUND
    )
    canvas.alpha_composite(centered(symbol, big, big * 0.7))
    return canvas.resize((size, size), Image.LANCZOS)


symbol = load_symbol()
for name, scale in DENSITIES.items():
    folder = RES / f"mipmap-{name}"
    # Kanvas adaptif 108dp; logo 60dp muat di lingkaran aman 66dp.
    layer, height = round(108 * scale), 60 * scale
    centered(symbol, layer, height).save(folder / "ic_launcher_foreground.png", optimize=True)
    centered(silhouette(symbol), layer, height).save(
        folder / "ic_launcher_monochrome.png", optimize=True
    )
    legacy(symbol, round(48 * scale)).save(folder / "ic_launcher.png", optimize=True)
