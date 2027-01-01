"""Membuat audio untuk ayat yang teks King Fahad-nya diganti.

    python pengganti.py <akar repositori> [ayat ...]

Teksnya dari web/config/quran_translation.php, suaranya sama dengan buat.py.
Hasilnya disertakan di dalam aplikasi, karena berkas di rilis tidak boleh
berubah selama dipakai aplikasi yang sudah terpasang. Jalankan dari folder yang
berisi model, lalu dengarkan hasilnya. Jika ayatnya disebut (misalnya 13:22),
hanya itu yang dibuat.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

import sherpa_onnx

import buat


def main():
    root = Path(sys.argv[1])
    out = root / 'mobile/assets/audio/terjemahan'
    out.mkdir(parents=True, exist_ok=True)
    config = root / 'web/config/quran_translation.php'
    verses = json.loads(subprocess.run(
        ['php', '-r', 'echo json_encode((require $argv[1])["replacements"]);',
         str(config)], check=True, capture_output=True, text=True).stdout)

    tts = buat.load_tts()
    asr = sherpa_onnx.OfflineRecognizer.from_whisper(
        encoder=buat.ASR + 'encoder.int8.onnx',
        decoder=buat.ASR + 'decoder.int8.onnx',
        tokens=buat.ASR + 'tokens.txt', language='id', num_threads=4)

    only = sys.argv[2:] or list(verses)
    for key in only:
        verse = verses[key]
        # "WajahNya" dieja terpisah oleh model suara.
        text = re.sub(r'(?<=[a-z])(Nya|Ku)\b', lambda m: m[0].lower(), verse['text'])
        spoken = buat.spoken_text(text)
        best = max(
            (buat.record(tts, asr, spoken, *attempt) for attempt in buat.ATTEMPTS),
            key=lambda take: take['score'])
        surah, ayah = key.split(':')
        buat.save(best, out / f'{surah}_{ayah}')
        print(key, round(best['score'], 3), best['heard'], flush=True)


if __name__ == '__main__':
    main()
