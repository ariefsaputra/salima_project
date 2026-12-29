#!/usr/bin/env python3
"""Membuat assets/data/dzikir.json dari HadeethEnc.com.

Aturan isi: hanya hadis yang diriwayatkan Bukhari atau Muslim dan diberi
derajat sahih oleh HadeethEnc. Lafaz, transliterasi, arti, dan cara membaca di
bawah hanyalah penunjuk potongan: program berhenti jika salah satunya tidak
sama persis dengan teks sumber. Jangan menulis teks yang tidak ada di sana.

Ketentuan pemakaian: https://hadeethenc.com/ar/api-docs

    python3 tool/build_dzikir.py
"""

import json
import sys
import unicodedata
import urllib.request
from pathlib import Path

API = "https://hadeethenc.com/api/v1/hadeeths/multiple/?language={}&ids={}"
OUTPUT = Path(__file__).parent.parent / "assets/data/dzikir.json"

COLLECTIONS = [
    {
        "id": "pagi",
        "title": "Dzikir Pagi",
        "subtitle": "Bacaan dzikir di waktu pagi",
        "doa": False,
        "readings": ["sayyidul-istigfar", "juwairiyah", "tahlil-100", "tasbih-100"],
    },
    {
        "id": "petang",
        "title": "Dzikir Petang",
        "subtitle": "Bacaan dzikir di waktu petang",
        "doa": False,
        "readings": ["petang", "sayyidul-istigfar", "akhir-baqarah", "tasbih-100"],
    },
    {
        "id": "setelah-salat",
        "title": "Dzikir Setelah Salat",
        "subtitle": "Dzikir setelah salat wajib",
        "doa": False,
        "readings": ["istigfar-salat", "tahlil-mugirah", "tahlil-zubair", "tasbih-33"],
    },
    {
        "id": "tidur",
        "title": "Dzikir Tidur",
        "subtitle": "Bacaan sebelum tidur",
        "doa": False,
        "readings": ["tiga-surah", "bismika-rabbi", "alhamdulillah-tidur",
                     "rabbas-samawat", "tasbih-tidur"],
    },
    {
        "id": "salat-masjid",
        "title": "Azan & Masjid",
        "subtitle": "Setelah azan, masuk dan keluar masjid",
        "doa": True,
        "readings": ["azan", "masuk-masjid", "keluar-masjid"],
    },
    {
        "id": "harian",
        "title": "Doa Sehari-hari",
        "subtitle": "Makan, kamar kecil, bersin, dan marah",
        "doa": True,
        "readings": ["setelah-makan", "kamar-kecil", "menjawab-bersin",
                     "membalas-bersin", "marah"],
    },
    {
        "id": "bepergian",
        "title": "Doa Bepergian",
        "subtitle": "Naik kendaraan, singgah, dan pulang",
        "doa": True,
        "readings": ["safar", "singgah", "pulang"],
    },
    {
        "id": "kesulitan",
        "title": "Sakit & Kesulitan",
        "subtitle": "Menjenguk orang sakit, musibah, dan angin kencang",
        "doa": True,
        "readings": ["sakit", "kesulitan", "musibah", "angin"],
    },
    {
        "id": "istikharah",
        "title": "Doa Istikharah",
        "subtitle": "Memohon pilihan yang terbaik",
        "doa": True,
        "readings": ["istikharah"],
    },
    {
        "id": "umum",
        "title": "Doa-doa Nabi",
        "subtitle": "Doa yang dibaca atau diajarkan Nabi",
        "doa": True,
        "readings": ["kebaikan", "petunjuk", "teguh", "perbaiki", "ampunan",
                     "nikmat", "ilmu", "tepat"],
    },
    {
        "id": "quran",
        "title": "Doa dari Al-Qur'an",
        "subtitle": "Ayat yang berisi doa",
        "doa": True,
        "readings": ["q-kebaikan", "q-sabar", "q-maaf", "q-hati", "q-adam",
                     "q-salat", "q-orangtua", "q-ilmu", "q-keluarga"],
    },
]

# hadith: id di HadeethEnc. arabic, latin, translation, practice: potongan teks.
# Daftar potongan digabung dengan spasi. translation_from: hadis lain untuk
# arti dari lafaz yang sama, jika terjemahan hadisnya hanya transliterasi.
READINGS = {
    "sayyidul-istigfar": {
        "title": "Sayyidul Istigfar",
        "hadith": "5503",
        "arabic": ("اللَّهُمَّ أَنْتَ رَبِّي", "إِلَّا أَنْتَ»"),
        "latin": ("Allāhumma anta rabbī", "illā anta."),
        "translation": ("Ya Allah! Engkau adalah", "selain Engkau"),
    },
    "juwairiyah": {
        "title": "Tasbih sebanyak makhluk-Nya",
        "hadith": "5508",
        "arabic": ("سُبْحَانَ اللهِ وَبِحَمْدِهِ", "كَلِمَاتِهِ"),
        "latin": ("Subḥānallāhi", "kalimātihi"),
        "translation": ("Mahasuci Allah", "kalimat-Nya"),
        "counters": [["Dibaca", 3]],
    },
    "tahlil-100": {
        "title": "Tahlil 100 kali sehari",
        "hadith": "65905",
        "arabic": ("لاَ إِلَهَ إِلَّا اللَّهُ", "شَيْءٍ قَدِيرٌ"),
        "latin": ("Lā ilāha", "qadīr"),
        "translation": ("Tiada Tuhan yang berhak", "atas segala sesuatu"),
        "translation_from": "10948",
        "counters": [["Dibaca", 100]],
    },
    "tasbih-100": {
        "title": "Tasbih 100 kali sehari",
        "hadith": "5516",
        "arabic": ("سُبْحَانَ اللهِ", "وَبِحَمْدِهِ"),
        "latin": ("Subḥānallāh", "biḥamdihi"),
        "translation": ("Mahasuci Allah", "aku memuji-Nya"),
        "translation_from": "5508",
        "counters": [["Dibaca", 100]],
    },
    "petang": {
        "title": "Memasuki waktu petang",
        "hadith": "3008",
        "arabic": [("أمسينا وأمسى", "لا شريك له"), ("له الملك", "عذاب في القبر")],
        "translation": [("Kami memasuki waktu sore", "sekutu bagi-Nya."),
                        ("Bagi-Nya-lah segala kekuasaan", "azab kubur.")],
    },
    "akhir-baqarah": {
        "title": "Dua ayat terakhir Al-Baqarah",
        "hadith": "6274",
        "verses": ["2:285-286"],
        "practice": ("Siapa saja yang membaca", "mencukupinya."),
    },
    "istigfar-salat": {
        "title": "Istigfar dan pujian setelah salam",
        "hadith": "10947",
        "practice": ("Apabila Rasulullah", "lalu membaca"),
        "arabic": ("اللَّهُمَّ أَنْتَ السَّلَامُ", "وَالْإِكْرَامِ"),
        "latin": ("Allāhumma antas", "wal-ikrām"),
        "translation": ("Ya Allah, Engkaulah", "kebaikan"),
        "counters": [["Istigfar", 3]],
    },
    "tahlil-mugirah": {
        "title": "Tahlil setelah salat wajib",
        "hadith": "65102",
        "arabic": ("لَا إِلَهَ إِلَّا اللهُ", "مِنْكَ الْجَدُّ"),
        "latin": ("Lā ilāha", "minkal-jaddu"),
        "translation": ("Tidak ada Tuhan", "siksa-Mu"),
    },
    "tahlil-zubair": {
        "title": "Tahlil di akhir setiap salat",
        "hadith": "6203",
        "arabic": ("لَا إِلَهَ إِلَّا اللهُ", "الْكَافِرُونَ"),
        "latin": ("Lā ilāha", "karihal-kāfirūn"),
        "translation": ("Tiada sembahan", "tidak menyukai"),
    },
    "tasbih-33": {
        "title": "Tasbih, tahmid, dan takbir",
        "hadith": "10948",
        "practice": ("Siapa yang bertasbih", "dengan membaca"),
        "arabic": ("لَا إِلَهَ إِلَّا اللهُ", "شَيْءٍ قَدِيرٌ"),
        "latin": ("Lā ilāha", "qadīr"),
        "translation": ("Tiada Tuhan", "atas segala sesuatu"),
        "counters": [["Tasbih", 33], ["Tahmid", 33], ["Takbir", 33]],
    },
    "tiga-surah": {
        "title": "Al-Ikhlas, Al-Falaq, dan An-Nas",
        "hadith": "65060",
        "practice": ("Apabila Nabi ﷺ pergi", "tiga kali."),
        "verses": ["112:1-4", "113:1-5", "114:1-6"],
        "counters": [["Dibaca", 3]],
    },
    "bismika-rabbi": {
        "title": "Berbaring di tempat tidur",
        "hadith": "6034",
        "arabic": ("باسمك ربي", "الصالحين"),
        "translation": ("Dengan nama-Mu", "yang saleh."),
    },
    "alhamdulillah-tidur": {
        "title": "Syukur sebelum tidur",
        "hadith": "5882",
        "arabic": ("الحمد لله", "مُؤْوِيَ"),
        "translation": ("Segala puji", "dan perlindungan.\""),
    },
    "rabbas-samawat": {
        "title": "Berbaring di sisi kanan",
        "hadith": "6335",
        "arabic": ("اللهم ربَّ السماواتِ", "من الفقر"),
        "translation": ("Ya Allah! Tuhan langit", "kefakiran."),
    },
    "tasbih-tidur": {
        "title": "Tasbih, tahmid, dan takbir",
        "hadith": "6076",
        "practice": ("Apabila kalian hendak tidur", "takbirlah 34 kali."),
        "counters": [["Tasbih", 33], ["Tahmid", 33], ["Takbir", 34]],
    },
    "azan": {
        "title": "Setelah mendengar azan",
        "hadith": "10635",
        "arabic": ("اللَّهُمَّ رَبَّ", "وَعَدْتَهُ"),
        "latin": ("Allāhumma rabba", "wa'adtahu"),
        "translation": ("Ya Allah! Tuhan pemilik", "janjikan kepadanya"),
    },
    "masuk-masjid": {
        "title": "Masuk masjid",
        "hadith": "65092",
        "arabic": ("اللَّهُمَّ افْتَحْ", "رَحْمَتِكَ"),
        "latin": ("Allāhumma-ftaḥ", "raḥmatik"),
        "translation": ("Ya Allah, bukakanlah", "rahmat-Mu"),
    },
    "keluar-masjid": {
        "title": "Keluar masjid",
        "hadith": "65092",
        "arabic": ("اللَّهُمَّ إِنِّي", "فَضْلِكَ"),
        "latin": ("Allāhumma innī", "faḍlik"),
        "translation": ("Ya Allah, aku memohon", "karunia-Mu"),
    },
    "setelah-makan": {
        "title": "Setelah makan",
        "hadith": "4828",
        "arabic": ("الحَمْدُ للهِ", "رَبَّنَا"),
        "translation": ("Segala puji", "kami."),
    },
    "kamar-kecil": {
        "title": "Masuk kamar kecil",
        "hadith": "3150",
        "arabic": ("اللَّهُمَّ إِنِّي", "وَالخَبَائِثِ"),
        "latin": ("Allāhumma innī", "khabā`iṡ"),
        "translation": ("Ya Allah, aku", "perempuan"),
    },
    "menjawab-bersin": {
        "title": "Mendengar orang bersin",
        "hadith": "3433",
        "practice": ("Jika salah seorang", "hendaklah mengucapkan"),
        "arabic": ("يَرْحَمُكَ", "الله"),
        "latin": ("Yarḥamukallāh", ""),
        "translation": ("Semoga Allah", "merahmatimu"),
    },
    "membalas-bersin": {
        "title": "Balasan orang yang bersin",
        "hadith": "3433",
        "arabic": ("يَهْدِيكُم", "بَالَكُم"),
        "latin": ("Yahdīkumullāhu", "bālakum"),
        "translation": ("Semoga Allah memberimu", "keadaanmu"),
    },
    "marah": {
        "title": "Saat marah",
        "hadith": "3578",
        "arabic": ("أَعُوذُ بِاللَّهِ", "الشَّيْطَانِ"),
        "latin": ("A'ūżu", "syaiṭān"),
        "translation": ("Aku berlindung", "dari setan"),
    },
    "safar": {
        "title": "Berangkat naik kendaraan",
        "hadith": "6003",
        "practice": ("Rasulullah -", "kemudian membaca"),
        "arabic": ("سبحان الذي", "والأهل والولد"),
        "latin": ("Subḥānallażī", "wal-walad"),
        "translation": ("Mahasuci Allah yang", "keluarga dan anak"),
        "counters": [["Takbir", 3]],
    },
    "singgah": {
        "title": "Singgah di suatu tempat",
        "hadith": "5932",
        "arabic": ("أَعُوذُ بِكَلِمَاتِ", "مَا خَلَقَ"),
        "latin": ("A'ūżu", "khalaq"),
        "translation": ("Aku berlindung", "Dia ciptakan"),
    },
    "pulang": {
        "title": "Pulang dari bepergian",
        "hadith": "6003",
        "practice": ("Ketika beliau pulang", "dan menambahi"),
        "arabic": ("آيبون", "حامدون"),
        "latin": ("āyibūna", "ḥāmidūn"),
        "translation": ("Kami kembali kepada Allah", "kami memuji"),
    },
    "sakit": {
        "title": "Menjenguk orang sakit",
        "hadith": "5542",
        "arabic": ("أَذْهِبِ الْبَاسَ", "سَقَمًا"),
        "latin": ("Ażhibil", "saqaman"),
        "translation": ("Hilangkanlah", "meninggalkan penyakit"),
    },
    "kesulitan": {
        "title": "Saat mengalami kesulitan",
        "hadith": "5141",
        "arabic": ("لَا إِلَهَ إِلَّا اللهُ", "الْعَرْشِ الْكَرِيمِ"),
        "latin": ("Lā ilāha", "karīm"),
        "translation": ("Tidak ada tuhan", "yang mulia"),
    },
    "musibah": {
        "title": "Saat ditimpa musibah",
        "hadith": "65772",
        # Di antara dua potongan, sumbernya menyisipkan rujukan [البقرة: 156].
        "arabic": [("إِنَّا لِلهِ", "رَاجِعُونَ"), ("اللَّهُمَّ أْجُرْنِي", "خَيْرًا مِنْهَا")],
        "latin": ("Innā lillāhi", "minhā"),
        "translation": ("Sesungguhnya kami milik", "yang lebih baik"),
    },
    "angin": {
        "title": "Saat angin kencang",
        "hadith": "8956",
        "arabic": ("اللَّهُمَّ إنِّي", "أُرسِلت به»"),
        "translation": ("Ya Allah! Sesungguhnya", "angin tersebut'."),
    },
    "istikharah": {
        "title": "Doa setelah salat istikharah",
        "hadith": "3293",
        "practice": ("Apabila salah seorang", "membaca doa"),
        "arabic": [("اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ", "أَمْرِي"),
                   ("فَاقْدُرْهُ لِي", "أَمْرِي"),
                   ("فَاصْرِفْهُ عَنِّي", "أَرْضِنِي")],
        "translation": [("Ya Allah! Sesungguhnya aku", "kesudahan urusanku"),
                        ("maka tetapkanlah", "kesudahan urusanku"),
                        ("maka palingkanlah", "rida kepadanya")],
    },
    "kebaikan": {
        "title": "Kebaikan dunia dan akhirat",
        "hadith": "5502",
        "arabic": ("اللَّهُمَّ رَبَّنَا", "النَّارِ"),
        "latin": ("allāhumma rabbanā", "ażābbannār"),
        "translation": ("Ya Allah, Tuhan kami", "api neraka"),
    },
    "petunjuk": {
        "title": "Petunjuk dan ketakwaan",
        "hadith": "3596",
        "arabic": ("اللهُمَّ إِنِّي", "وَالْغِنَى"),
        "translation": ("Ya Allah! Sesungguhnya", "kecukupan."),
    },
    "teguh": {
        "title": "Hati yang taat",
        "hadith": "6331",
        "arabic": ("اللهُمَّ مُصَرِّفَ", "طَاعَتِكَ"),
        "latin": ("Allāhumma muṣarrifal", "ṭā'atika"),
        "translation": ("Ya Allah, Tuhan yang", "kepada-Mu"),
    },
    "perbaiki": {
        "title": "Kebaikan agama, dunia, dan akhirat",
        "hadith": "5482",
        "arabic": ("اللهُمَّ أَصْلِحْ", "كُلِّ شَرٍّ"),
        "translation": ("Ya Allah! Perbaikilah", "keburukan bagiku."),
    },
    "ampunan": {
        "title": "Memohon ampunan",
        "hadith": "5483",
        "arabic": ("رَبِّ اغْفِرْ لِي", "شَيْءٍ قَدِيرٌ"),
        "latin": ("Rabbi-gfir lī", "qadīr"),
        "translation": ("Ya Tuhanku! Ampuni", "atas segala sesuatu"),
    },
    "nikmat": {
        "title": "Berlindung dari hilangnya nikmat",
        "hadith": "5488",
        "arabic": ("اللهُمَّ إِنِّي", "سَخَطِكَ"),
        "translation": ("Ya Allah! Sesungguhnya", "murka-Mu."),
    },
    "ilmu": {
        "title": "Berlindung dari ilmu yang tidak bermanfaat",
        "hadith": "5878",
        "arabic": ("اللهُمَّ إِنِّي", "يُسْتَجَابُ لَهَا"),
        "latin": ("Allāhumma innī", "yustajābu lahā."),
        "translation": ("Ya Allah, sesungguhnya", "tidak terkabul."),
    },
    "tepat": {
        "title": "Petunjuk dan ketepatan",
        "hadith": "5915",
        "arabic": ("اللهُمَّ اهْدِنِي", "وَسَدِّدْنِي"),
        "translation": ("Ya Allah! Tunjukilah", "dalam bertindak."),
    },
    "q-kebaikan": {"title": "Kebaikan dunia dan akhirat", "verses": ["2:201"]},
    "q-sabar": {"title": "Kesabaran dan keteguhan", "verses": ["2:250"]},
    "q-maaf": {"title": "Maaf, ampunan, dan rahmat", "verses": ["2:286"]},
    "q-hati": {"title": "Hati yang tetap dalam petunjuk", "verses": ["3:8"]},
    "q-adam": {"title": "Mengakui kesalahan", "verses": ["7:23"]},
    "q-salat": {"title": "Keluarga yang menjaga salat", "verses": ["14:40-41"]},
    "q-orangtua": {"title": "Doa untuk orang tua", "verses": ["17:24"]},
    "q-ilmu": {"title": "Memohon tambahan ilmu", "verses": ["20:114"]},
    "q-keluarga": {"title": "Pasangan dan keturunan", "verses": ["25:74"]},
}


def fetch(language, ids):
    request = urllib.request.Request(
        API.format(language, ",".join(ids)), headers={"User-Agent": "dzikir-builder/1.0"}
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return {str(item["id"]): item for item in json.load(response)}


def skeleton(text):
    """Teks tanpa harakat, dan posisi asal setiap hurufnya.

    Urutan penulisan harakat berbeda-beda, jadi penunjuk dicari tanpa harakat.
    Yang disimpan tetap potongan asli dari sumber.
    """
    kept = [
        (c, i) for i, c in enumerate(text)
        if not unicodedata.combining(c) and unicodedata.category(c) != "Cf"
    ]
    return "".join(c for c, _ in kept), [i for _, i in kept] + [len(text)]


def cut(text, pieces, label):
    """Potongan `text` dari kata awal sampai kata akhir, berurutan, satu per baris."""
    letters, origin = skeleton(text)
    found, position = [], 0
    for start, end in pieces if isinstance(pieces, list) else [pieces]:
        first, last = skeleton(start)[0], skeleton(end)[0]
        begin = letters.find(first, position)
        stop = letters.find(last, begin + len(first)) if begin >= 0 else -1
        if stop < 0:
            sys.exit(f"{label}: potongan tidak ada di sumber: {start} … {end}")
        position = stop + len(last)
        piece = text[origin[begin]:origin[position]]
        # Kutip penutup hanya penanda batas, bukan bagian bacaan.
        found.append(piece.strip().rstrip("»\"'."))
    return "\n".join(found)


def main():
    readings = READINGS
    used = [key for item in COLLECTIONS for key in item["readings"]]
    if set(used) != set(readings):
        sys.exit(f"Daftar bacaan tidak cocok: {set(used) ^ set(readings)}")

    ids = sorted(
        {r[k] for r in readings.values() for k in ("hadith", "translation_from") if k in r}
    )
    indonesian, arabic = fetch("id", ids), fetch("ar", ids)

    for key in ids:
        grade, source = arabic[key]["grade"], arabic[key]["attribution"]
        # "حسن", "صحيح لغيره", "إسناده صحيح", dan lainnya tidak diterima.
        if grade != "صحيح" or indonesian[key]["grade"] not in ("Sahih", "Hadis sahih"):
            sys.exit(f"{key}: derajatnya {grade}")
        if key in {r.get("hadith") for r in readings.values()} and not any(
            name in source for name in ("البخاري", "مسلم", "متفق عليه")
        ):
            sys.exit(f"{key}: {source}")

    built = {}
    for key, spec in readings.items():
        item = {"title": spec["title"]}
        if "hadith" in spec:
            number = spec["hadith"]
            item["hadith"] = number
            translated = indonesian[number]["hadeeth"]
            sources = {
                "arabic": arabic[number]["hadeeth"],
                "latin": translated,
                "practice": translated,
                "translation": indonesian[spec.get("translation_from", number)]["hadeeth"],
            }
            for field, text in sources.items():
                if field in spec:
                    item[field] = cut(text, spec[field], f"{key}.{field}")
        for field in ("verses", "counters"):
            if field in spec:
                item[field] = spec[field]
        built[key] = item

    output = {
        "collections": [
            {**c, "readings": [built[key] for key in c["readings"]]} for c in COLLECTIONS
        ],
        "hadiths": {
            key: {
                "arabic": arabic[key]["hadeeth"].strip(),
                "translation": indonesian[key]["hadeeth"].strip(),
                "grade": indonesian[key]["grade"],
                "attribution": indonesian[key]["attribution"],
            }
            for key in ids
            if any(r.get("hadith") == key for r in readings.values())
        },
    }
    OUTPUT.write_text(
        json.dumps(output, ensure_ascii=False, indent=1) + "\n", encoding="utf-8"
    )
    for item in output["collections"]:
        print(item["title"], len(item["readings"]))


if __name__ == "__main__":
    main()
