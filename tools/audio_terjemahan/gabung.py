"""Menggabungkan audio per ayat menjadi satu berkas per surah.

    python gabung.py <folder audio> <folder keluaran>

`001.bin` berisi berkas Ogg ayat 1, 2, dan seterusnya, disambung tanpa jeda.
`indeks.json` memuat ukuran tiap ayat dalam byte, jadi aplikasi dapat meminta
satu ayat saja dengan HTTP Range. Salinannya ada di aplikasi:
`mobile/assets/data/translation_audio.json`. GitHub membatasi 1.000 berkas per
rilis, sehingga 6.236 berkas terpisah tidak bisa dipakai.
"""

import json
import sys
from pathlib import Path

source, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)

# Ayat yang dibuat ulang ada di folder `ulang-*`. Hasil barunya dipakai jika
# lebih cocok dengan teksnya, atau jika ejaan untuk suaranya sudah diperbaiki.
rows = {}
reports = sorted(source.rglob('laporan-*.json'),
                 key=lambda file: file.parent.name.startswith('ulang'))
for file in reports:
    for row in json.loads(file.read_text(encoding='utf-8')):
        old = rows.get(row['key'])
        if (old is None or row['spoken'] != old['spoken']
                or row['score'] > old['score']):
            surah, ayah = map(int, row['key'].split(':'))
            rows[row['key']] = {
                **row, 'file': file.parent / f'{surah:03}{ayah:03}.ogg'}

files = sorted((row.pop('file') for row in rows.values()),
               key=lambda file: file.name)
assert len(files) == 6236, len(files)

sizes = {}
for file in files:
    data = file.read_bytes()
    assert data[:4] == b'OggS', file
    surah, ayah = int(file.stem[:3]), int(file.stem[3:])
    ayahs = sizes.setdefault(surah, [])
    ayahs.append(len(data))
    assert len(ayahs) == ayah, file
    with open(out / f'{surah:03}.bin', 'ab' if ayah > 1 else 'wb') as pack:
        pack.write(data)
(out / 'indeks.json').write_text(json.dumps(sizes, separators=(',', ':')))

report = sorted(rows.values(), key=lambda row: row['score'])
(out / 'laporan.json').write_text(
    json.dumps(report, ensure_ascii=False, indent=1), encoding='utf-8')

print('ukuran MB', sum(map(sum, sizes.values())) / 1e6)
print('durasi jam', sum(row['seconds'] for row in report) / 3600)
for limit in (0.98, 0.95, 0.9, 0.8):
    print('di bawah', limit, sum(row['score'] < limit for row in report))
