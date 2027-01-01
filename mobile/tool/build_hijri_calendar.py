#!/usr/bin/env python3
"""Membuat assets/data/hijri_calendar.json: awal bulan hijriah, hari raya, dan puasa.

Awal bulan dihitung dengan kriteria MABIMS yang dipakai Kementerian Agama:
bulan baru dimulai jika saat Magrib, di suatu tempat di Indonesia, tinggi hilal
minimal 3 derajat dan elongasinya minimal 6,4 derajat. Program berhenti jika
hasilnya berbeda dari OFFICIAL. Jika sidang isbat menetapkan tanggal lain,
tulis di DECIDED.

Isi puasa mengikuti aturan dzikir: hanya hadis sahih riwayat Bukhari atau
Muslim di HadeethEnc, dan teksnya tidak pernah ditulis sendiri. Pengecualian
yang disetujui Arief hanya OTHER_COLLECTIONS, yang juga sahih menurut HadeethEnc.

    pip install ephem
    python3 tool/build_hijri_calendar.py
"""

import json
import math
import sys
from datetime import date, datetime, timedelta
from pathlib import Path

import ephem

from build_dzikir import fetch

OUTPUT = Path(__file__).parent.parent / "assets/data/hijri_calendar.json"

FIRST_YEAR, LAST_YEAR = 1447, 1456
# Ijtimak pertama yang dihitung menentukan 1 Muharam FIRST_YEAR.
FIRST_CONJUNCTION_AFTER = "2025/6/20"

# Titik-titik di tepi barat, utara, dan selatan, tempat hilal paling mudah
# memenuhi kriteria, serta beberapa di tengah dan timur.
PLACES = [
    (5.89, 95.32), (5.55, 95.32), (4.14, 96.13), (1.28, 97.61), (-0.95, 100.35),
    (-2.0, 99.6), (-3.8, 102.26), (-5.35, 102.3), (-5.19, 103.93), (-7.03, 106.55),
    (-7.73, 109.0), (-8.2, 111.1), (-8.7, 115.2), (-10.9, 122.8), (-0.03, 109.33),
    (3.3, 117.6), (5.55, 126.58), (1.49, 124.84), (-3.7, 128.2), (-2.5, 140.7),
    (-8.5, 140.4),
]

# Ketetapan sidang isbat yang berbeda dari hitungan: {(tahun, bulan): tanggal}.
DECIDED = {}

# Sidang isbat 1447 H, dan SKB 3 Menteri tentang hari libur 2027. Hari libur
# yang bukan tanggal 1 dipakai untuk menghitung mundur awal bulannya.
OFFICIAL = {
    (1447, 9, 1): "2026-02-19",
    (1448, 7, 27): "2027-01-05",
    (1448, 10, 1): "2027-03-10",
    (1448, 12, 10): "2027-05-17",
    (1449, 1, 1): "2027-06-06",
    (1449, 3, 12): "2027-08-15",
    (1449, 7, 27): "2027-12-26",
}

# kind: raya, sunnah, wajib, atau dilarang. Tanpa days: berlaku untuk bulannya,
# dan `when` menjelaskan harinya. weekdays: 1 = Senin. Tanpa month: setiap bulan kecuali `except`.
EVENTS = [
    {"title": "Idul Fitri", "kind": "raya", "month": 10, "days": [1],
     "note": "Hari raya. Tidak boleh berpuasa.", "hadiths": ["4527"]},
    {"title": "Idul Adha", "kind": "raya", "month": 12, "days": [10],
     "note": "Hari raya. Tidak boleh berpuasa.", "hadiths": ["4527"]},
    {"title": "Hari Tasyrik", "kind": "dilarang", "month": 12, "days": [11, 12, 13],
     "note": "Hari makan dan minum, bukan hari berpuasa.", "hadiths": ["65519"]},
    {"title": "Puasa Tasu'a", "kind": "sunnah", "month": 1, "days": [9],
     "note": "Puasa sunnah sehari sebelum Asyura.", "hadiths": ["6217"]},
    {"title": "Puasa Asyura", "kind": "sunnah", "month": 1, "days": [10],
     "note": "Puasa sunnah pada 10 Muharam.", "hadiths": ["10121", "65874"]},
    {"title": "Puasa Arafah", "kind": "sunnah", "month": 12, "days": [9],
     "note": "Puasa sunnah bagi yang tidak sedang berhaji.",
     "hadiths": ["65874", "65654"]},
    {"title": "Puasa Ramadan", "kind": "wajib", "month": 9, "when": "Sebulan penuh",
     "note": "Puasa wajib.", "hadiths": ["65000"]},
    {"title": "Puasa Syawal", "kind": "sunnah", "month": 10,
     "when": "Enam hari, mulai 2 Syawal",
     "note": "Puasa sunnah setelah puasa Ramadan.", "hadiths": ["65523"]},
    {"title": "Puasa di bulan Muharam", "kind": "sunnah", "month": 1,
     "when": "Sepanjang bulan",
     "note": "Bulan yang dianjurkan untuk puasa sunnah.", "hadiths": ["11261"]},
    {"title": "Puasa di bulan Syakban", "kind": "sunnah", "month": 8,
     "when": "Sebagian besar bulan",
     "note": "Bulan Nabi ﷺ paling banyak berpuasa sunnah.", "hadiths": ["6213"]},
    {"title": "Puasa tiga hari", "kind": "sunnah", "except": [9],
     "when": "Tiga hari setiap bulan",
     "note": "Puasa sunnah bulanan, harinya bebas.", "hadiths": ["4538", "10111"]},
    {"title": "Puasa Ayyamul Bidh", "kind": "sunnah", "except": [9],
     "days": [13, 14, 15],
     "note": "Puasa sunnah di pertengahan bulan.", "hadiths": ["10108"]},
    {"title": "Puasa Senin dan Kamis", "kind": "sunnah", "except": [9],
     "weekdays": [1, 4], "when": "Setiap Senin dan Kamis",
     "note": "Puasa sunnah pekanan.", "hadiths": ["6183"]},
]

# 10108 memuat tiga riwayat. Hanya riwayat Qatadah yang dinilai sahih di sana,
# jadi hanya bagian itu yang dipakai, dengan perawi dari data Arabnya.
OTHER_COLLECTIONS = {"6183", "10108"}
QATADAH_GRADE = "حديث قتادة صحيح"
QATADAH = {
    "grade": "Sahih",
    "attribution": "HR. Abu Daud, Nasa'i, dan Ibnu Majah",
}

# Sebutan singkat, agar muat di pesan kecil.
ATTRIBUTIONS = {
    "رواه مسلم": "HR. Muslim",
    "متفق عليه": "Muttafaq 'alaih",
    "رواه الترمذي والنسائي وابن ماجه وأحمد":
        "HR. Tirmizi, Nasa'i, Ibnu Majah, dan Ahmad",
}


def crescent_visible(day):
    """Apakah kriteria MABIMS terpenuhi saat Magrib di salah satu tempat."""
    for latitude, longitude in PLACES:
        place = ephem.Observer()
        place.lat, place.lon = str(latitude), str(longitude)
        place.pressure, place.horizon = 0, "-0:34"
        noon = datetime(day.year, day.month, day.day, 12)
        place.date = ephem.Date(noon - timedelta(hours=longitude / 15))
        place.date = place.next_setting(ephem.Sun())
        sun, moon = ephem.Sun(place), ephem.Moon(place)
        altitude = math.degrees(moon.alt)
        if altitude <= 0:
            continue
        # Refraksi (rumus Bennett), karena yang dipakai tinggi yang terlihat.
        altitude += 1 / math.tan(math.radians(altitude + 7.31 / (altitude + 4.4))) / 60
        elongation = math.degrees(
            ephem.separation((sun.g_ra, sun.g_dec), (moon.g_ra, moon.g_dec))
        )
        if altitude >= 3 and elongation >= 6.4:
            return True
    return False


def month_starts():
    starts = {}
    conjunction = ephem.next_new_moon(FIRST_CONJUNCTION_AFTER)
    for index in range((LAST_YEAR - FIRST_YEAR + 1) * 12 + 1):
        month = (FIRST_YEAR + index // 12, index % 12 + 1)
        day = (conjunction.datetime() + timedelta(hours=7)).date()
        first = day + timedelta(days=1 if crescent_visible(day) else 2)
        starts[month] = date.fromisoformat(DECIDED.get(month, first.isoformat()))
        conjunction = ephem.next_new_moon(conjunction + 1)

    days = list(starts.values())
    if any((b - a).days not in (29, 30) for a, b in zip(days, days[1:])):
        sys.exit("Ada bulan yang panjangnya bukan 29 atau 30 hari")
    for (year, month, day), official in OFFICIAL.items():
        found = starts[year, month] + timedelta(days=day - 1)
        if found.isoformat() != official:
            sys.exit(f"{day}/{month}/{year} H: {found}, resminya {official}")
    return [day.isoformat() for day in days]


def paragraph(text, start):
    """Satu riwayat utuh dari teks yang memuat beberapa riwayat."""
    found = [line.strip() for line in text.splitlines() if line.startswith(start)]
    if len(found) != 1:
        sys.exit(f"Riwayat tidak ada di sumber: {start}")
    return found[0]


def hadiths():
    ids = sorted({number for event in EVENTS for number in event["hadiths"]})
    indonesian, arabic = fetch("id", ids), fetch("ar", ids)
    result = {}
    for key in ids:
        source, translated = arabic[key], indonesian.get(key)
        if key == "10108":
            if QATADAH_GRADE not in source["grade"]:
                sys.exit(f"{key}: {source['grade']}")
            result[key] = {
                **QATADAH,
                "arabic": paragraph(source["hadeeth"], "عن قتادة بن ملحان"),
                "translation": paragraph(
                    translated["hadeeth"], "Dari Qatādah bin Milḥān"
                ),
            }
            continue
        if source["grade"] != "صحيح" or key not in OTHER_COLLECTIONS and not any(
            name in source["attribution"] for name in ("البخاري", "مسلم", "متفق عليه")
        ):
            sys.exit(f"{key}: {source['grade']}, {source['attribution']}")
        # Sebagian hadis belum diterjemahkan; aplikasi menampilkan keterangan.
        result[key] = {
            "arabic": source["hadeeth"].strip(),
            "translation": translated and translated["hadeeth"].strip(),
            "grade": translated["grade"] if translated else "Sahih",
            "attribution": ATTRIBUTIONS[source["attribution"]],
        }
    return result


def main():
    output = {
        "first_year": FIRST_YEAR,
        # Yang terakhir hanya menandai akhir bulan sebelumnya.
        "month_starts": month_starts(),
        "events": EVENTS,
        "hadiths": hadiths(),
    }
    OUTPUT.write_text(
        json.dumps(output, ensure_ascii=False, indent=1) + "\n", encoding="utf-8"
    )
    print(len(output["month_starts"]) - 1, "bulan,", len(output["hadiths"]), "hadis")


if __name__ == "__main__":
    main()
