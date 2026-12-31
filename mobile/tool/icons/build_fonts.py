"""Membuat font ikon Salima dari gambar di icons.mjs.

    node tool/icons/export_svg.mjs /tmp/salima-ikon
    pip install fonttools picosvg
    python tool/icons/build_fonts.py /tmp/salima-ikon assets/fonts/salima_icons

Kode ikon mengikuti urutan di icons.mjs, mulai dari 0xe000. Tambahkan ikon baru
di akhir daftar supaya kode yang sudah dipakai AppIcons tidak bergeser.
"""

import re
import sys
from pathlib import Path

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from picosvg.svg import SVG

EM = 960
FIRST = 0xE000
MAIN, ACCENT = "#174E40", "#B58B38"


def glyph(svg_file, color=None):
    """Glif dari SVG; `color` memilih satu lapisan warna saja."""
    pen = TTGlyphPen(None)
    if svg_file.exists():
        source = svg_file.read_text().replace("currentColor", MAIN)
        merged = pathops.Path()
        for shape in SVG.fromstring(source).topicosvg().shapes():
            if color and shape.fill.lower() != color.lower():
                continue
            parse_path(shape.as_path().d, merged.getPen())
        merged.simplify(fix_winding=True, clockwise=False)
        scale = EM / 24
        merged.draw(
            TransformPen(
                Cu2QuPen(pen, max_err=0.5, reverse_direction=False),
                (scale, 0, 0, -scale, 0, EM),
            )
        )
    return pen.glyph()


def build(family, glyphs, target):
    names = [name for name, _ in glyphs]
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder([".notdef", *names])
    fb.setupCharacterMap({FIRST + i: name for i, name in enumerate(names)})
    fb.setupGlyf({".notdef": TTGlyphPen(None).glyph(), **dict(glyphs)})
    glyf = fb.font["glyf"]
    fb.setupHorizontalMetrics(
        {n: (EM, getattr(glyf[n], "xMin", 0)) for n in fb.font.getGlyphOrder()}
    )
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    fb.setupNameTable({"familyName": family, "styleName": "Regular"})
    fb.setupOS2(
        sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0
    )
    fb.setupPost()
    # Tanggal tetap, supaya hasilnya sama setiap kali dibuat.
    fb.updateHead(created=0, modified=0)
    fb.font.recalcTimestamp = False
    fb.save(target / f"{family}.ttf")


def main(svgs, target):
    source = (Path(__file__).parent / "icons.mjs").read_text()
    names = re.findall(r"^ \['([a-z-]+)',", source, re.M)
    target.mkdir(parents=True, exist_ok=True)
    two_tone = svgs / "dwiwarna-terang"
    for family, folder, color in [
        ("SalimaIcons", svgs / "garis", None),
        ("SalimaIconsFill", svgs / "isi", None),
        ("SalimaIconsMain", two_tone, MAIN),
        ("SalimaIconsAccent", two_tone, ACCENT),
    ]:
        build(family, [(n, glyph(folder / f"{n}.svg", color)) for n in names], target)
    for i, name in enumerate(names):
        print(f"{FIRST + i:#06x} {name}")


main(Path(sys.argv[1]), Path(sys.argv[2]))
