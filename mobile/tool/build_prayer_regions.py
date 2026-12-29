#!/usr/bin/env python3
"""Membuat assets/data/prayer_regions.json untuk mencari kota dari koordinat.

Batas wilayah: geoBoundaries gbOpen IDN ADM2 (BPS, WFP, OCHA), CC BY 3.0 IGO.
Kota dan zona waktu: API jadwal salat MyQuran.

    pip install 'shapely>=2.1'
    python3 tool/build_prayer_regions.py
"""

import json
import re
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import shapely
from shapely.geometry import shape

BOUNDARIES = (
    "https://media.githubusercontent.com/media/wmgeolab/geoBoundaries/main/"
    "releaseData/gbOpen/IDN/ADM2/geoBoundaries-IDN-ADM2_simplified.geojson"
)
API = "https://api.myquran.com/v3/sholat"
OUTPUT = Path(__file__).parent.parent / "assets/data/prayer_regions.json"

SCALE = 1000  # Koordinat dibulatkan ke 0,001 derajat, sekitar 110 m.
TOLERANCE = 0.004
MIN_ISLAND = 0.00005  # derajat persegi, sekitar 0,6 km2

# Bukan kabupaten/kota. Titik di sini memakai wilayah terdekat.
NOT_A_REGION = {"Danau", "Danau Toba", "Hutan", "Waduk Cirata", "Wadung Kedungombo"}

# Ejaan peta yang berbeda dari MyQuran.
RENAMED = {
    "Kota Jakarta Barat": "KOTA JAKARTA",
    "Kota Jakarta Pusat": "KOTA JAKARTA",
    "Kota Jakarta Selatan": "KOTA JAKARTA",
    "Kota Jakarta Timur": "KOTA JAKARTA",
    "Kota Jakarta Utara": "KOTA JAKARTA",
    "Kota Padangsidimpuan": "KOTA PADANGSIDEMPUAN",
    "Mahakam Hulu": "KAB. MAHAKAM ULU",
    "Pohuwato": "KAB. PAHUWATO",
    "Siau Tagulandang Biaro": "KAB. KEPULAUAN SIAU TAGULANDANG BIARO",
}

WITA = {
    "BALI", "NUSA TENGGARA BARAT", "NUSA TENGGARA TIMUR",
    "KALIMANTAN SELATAN", "KALIMANTAN TIMUR", "KALIMANTAN UTARA",
    "GORONTALO", "SULAWESI BARAT", "SULAWESI SELATAN", "SULAWESI TENGAH",
    "SULAWESI TENGGARA", "SULAWESI UTARA",
}
WIT = {"MALUKU", "MALUKU UTARA", "PAPUA", "PAPUA BARAT"}


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "curl/8"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return json.load(response)
        except OSError:
            if attempt == 3:
                raise


def key(name):
    """'KAB. BANYUASIN' dan 'Banyu Asin' menjadi sama; kota tetap terpisah."""
    return re.sub(r"[^A-Z]", "", name.upper().removeprefix("KAB. "))


def offset_of(province):
    return 9 if province in WIT else 8 if province in WITA else 7


def check_noon(name, offset, noon, geometry):
    """Dzuhur harus cocok dengan bujur. Menangkap salah kota atau zona waktu."""
    hour, minute = map(int, noon.split(":"))
    west, _, east, _ = geometry.bounds
    # 29 Desember: matahari terlambat sekitar 2 menit, ditambah ihtiyat.
    expected = lambda lon: 12 * 60 + (offset * 15 - lon) * 4 + 4
    if not expected(east) - 6 <= hour * 60 + minute <= expected(west) + 6:
        print(f"PERIKSA {name}: dzuhur {noon}, UTC+{offset}, bujur {west:.2f}-{east:.2f}")


def rings_of(geometry):
    polygons = getattr(geometry, "geoms", [geometry])
    largest = max(polygons, key=lambda polygon: polygon.area)
    for polygon in polygons:
        if polygon.area < MIN_ISLAND and polygon is not largest:
            continue
        for ring in [polygon.exterior, *polygon.interiors]:
            points = []
            for lon, lat in ring.coords[:-1]:
                point = (round(lon * SCALE), round(lat * SCALE))
                if not points or point != points[-1]:
                    points.append(point)
            if len(points) < 3:
                continue
            # Titik pertama utuh, berikutnya selisih dari titik sebelumnya.
            flat, previous = [], (0, 0)
            for point in points:
                flat += [point[0] - previous[0], point[1] - previous[1]]
                previous = point
            yield flat


def main():
    cities = {key(c["lokasi"]): c for c in fetch(f"{API}/kabkota/semua")["data"]}

    features = [
        f for f in fetch(BOUNDARIES)["features"]
        if f["properties"]["shapeName"] not in NOT_A_REGION
    ]
    names = [f["properties"]["shapeName"] for f in features]
    matched = [cities.get(key(RENAMED.get(name, name))) for name in names]
    missing = [name for name, city in zip(names, matched) if city is None]
    if missing:
        sys.exit(f"Tidak ada di MyQuran: {missing}")

    shapes = [shapely.make_valid(shape(f["geometry"])) for f in features]
    # Batas bersama disederhanakan sekaligus agar tidak ada celah.
    simplified = shapely.coverage_simplify(shapes, TOLERANCE)

    merged = {}
    for city, geometry in zip(matched, simplified):
        merged.setdefault(city["id"], (city["lokasi"], []))[1].append(geometry)

    def build(item):
        city_id, (name, parts) = item
        geometry = shapely.union_all(parts)
        data = fetch(f"{API}/jadwal/{city_id}/2026-12-29")["data"]
        if data["kabko"] != name:
            print(f"PERIKSA {name}: dijawab sebagai {data['kabko']}")
        offset = offset_of(data["prov"])
        (times,) = data["jadwal"].values()
        check_noon(name, offset, times["dzuhur"], geometry)
        return {
            "id": city_id,
            "name": name,
            "utc_offset": offset,
            "rings": list(rings_of(geometry)),
        }

    with ThreadPoolExecutor(6) as pool:
        regions = list(pool.map(build, merged.items()))

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(
        json.dumps({"scale": SCALE, "regions": regions}, separators=(",", ":")) + "\n"
    )
    print(f"{len(regions)} wilayah, {OUTPUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
