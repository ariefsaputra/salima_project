"""Membuat dan memeriksa audio terjemahan King Fahad untuk sebagian ayat.

    python buat.py <bagian> <jumlah bagian> <folder keluaran> [ayat ...]

Suara: Supertonic 3 (int8, rilis sherpa-onnx). Hasilnya didengarkan ulang oleh
Whisper lalu dibandingkan dengan teksnya, karena model suara kadang melewatkan
atau mengulang kata. Yang terlalu berbeda dibuat ulang. Jika ayatnya disebut
(misalnya 50:13), hanya itu yang dibuat, dengan lebih banyak percobaan.
"""

import difflib
import json
import re
import subprocess
import sys
import unicodedata
import urllib.request
from pathlib import Path

import numpy as np
import sherpa_onnx
import soundfile as sf

TRANSLATION = 134  # King Fahad Quran Complex, sama dengan bawaan aplikasi.
SPEAKER = 7  # F1-F5 lalu M1-M5, jadi 7 = M3.
# (langkah, kecepatan). Percobaan berikutnya hanya dipakai jika yang pertama
# terdengar berbeda dari teksnya.
ATTEMPTS = [(12, 0.95), (16, 0.92), (10, 0.95), (14, 0.9), (20, 0.95), (8, 1.0)]
GOOD = 0.9
LOUDNESS = 0.1  # RMS bagian yang bersuara.

TTS = 'sherpa-onnx-supertonic-3-tts-int8-2026-05-11/'
ASR = 'sherpa-onnx-whisper-small/small-'

PLAIN = dict(zip('āīūḥṣṡṭẓżḍĀĪŪḤṢṠṬẒŻḌῌ', 'aiuhsstzzdAIUHSSTZZDH'))

# Ejaan yang salah dibaca oleh model, misalnya Fir'awn menjadi "Fir Owen".
# Hanya untuk suara: teks di aplikasi tidak berubah.
SPELLING = {"Fir'awn": "Fira'un", "Syu'ayb": 'Syuaib', 'Quraisy': 'Quraish',
            'arasy': 'arash', 'Arasy': 'Arash', 'Lawh': 'Lauh'}


def shown_text(html):
    """Teks seperti di aplikasi: QuranAyah._withoutFootnotes."""
    footnote = re.compile(r'<sup\b[^<>]*>[^<>]*</sup>')
    while footnote.search(html):
        html = footnote.sub('', html)
    return re.sub(r'(?<=[^\W\d_])\d+', '', html).strip()


def spoken_text(text):
    """Huruf transliterasi diganti huruf biasa. Kata-katanya tidak berubah."""
    text = ''.join(PLAIN.get(c, c) for c in text.replace('\u00ad', ''))
    text = re.sub(r"(?<=[^\W\d_])[`'ʻʿʾ‘’](?=[^\W\d_])", '\0', text)
    text = re.sub(r"[`'ʻʿʾ‘’]", '', text).replace('\0', "'")
    for word, spelling in SPELLING.items():
        text = re.sub(rf'\b{word}', spelling, text)
    return re.sub(r'\s+([.,;?!])', r'\1', re.sub(r'\s+', ' ', text)).strip()


def pieces(text, limit=260):
    """Potongan di akhir kalimat, supaya ayat panjang tidak dibaca sekaligus."""
    parts = ['']
    for sentence in re.split(r'(?<=[.;?!])\s+', text):
        if parts[-1] and len(parts[-1]) + len(sentence) > limit:
            parts.append('')
        parts[-1] = f'{parts[-1]} {sentence}'.strip()
    return parts


def letters(text):
    text = unicodedata.normalize('NFD', text.lower())
    return re.sub(r'[^a-z]', '', text)


def similarity(expected, heard):
    a, b = letters(expected), letters(heard)
    return difflib.SequenceMatcher(None, a, b, autojunk=False).ratio()


def load_tts():
    model = sherpa_onnx.OfflineTtsSupertonicModelConfig(
        duration_predictor=TTS + 'duration_predictor.int8.onnx',
        text_encoder=TTS + 'text_encoder.int8.onnx',
        vector_estimator=TTS + 'vector_estimator.int8.onnx',
        vocoder=TTS + 'vocoder.int8.onnx',
        tts_json=TTS + 'tts.json',
        unicode_indexer=TTS + 'unicode_indexer.bin',
        voice_style=TTS + 'voice.bin',
    )
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            supertonic=model, num_threads=4)))


def speak(tts, text, steps, speed):
    out = []
    for piece in pieces(text):
        config = sherpa_onnx.GenerationConfig()
        config.sid, config.speed, config.num_steps = SPEAKER, speed, steps
        config.extra['lang'] = 'id'
        audio = tts.generate(piece, config)
        if out:
            out.append(np.zeros(int(audio.sample_rate * 0.3), np.float32))
        out.append(np.array(audio.samples, np.float32))
    samples = np.concatenate(out)
    voiced = samples[np.abs(samples) > 0.02]
    if len(voiced):
        samples = samples * (LOUDNESS / np.sqrt((voiced ** 2).mean()))
    peak = np.abs(samples).max()
    return (samples * 0.95 / peak if peak > 0.95 else samples), audio.sample_rate


def listen(asr, samples, rate):
    """Whisper hanya mendengar 30 detik, jadi dipotong di bagian paling sunyi."""
    heard, start = [], 0
    while start < len(samples):
        end = start + 27 * rate
        if end < len(samples):
            step = rate // 20
            spots = range(end - 8 * rate, end, step)
            end = min(spots, key=lambda i: np.abs(samples[i:i + 3 * step]).mean())
            end += step
        stream = asr.create_stream()
        stream.accept_waveform(rate, samples[start:end])
        asr.decode_stream(stream)
        heard.append(stream.result.text)
        start = end
    return ' '.join(heard)


def record(tts, asr, spoken, steps, speed):
    samples, rate = speak(tts, spoken, steps, speed)
    heard = listen(asr, samples, rate)
    return dict(samples=samples, rate=rate, heard=heard,
                score=similarity(spoken, heard))


def save(take, path):
    """Menyimpan [path].ogg."""
    wav, ogg = path.with_suffix('.wav'), path.with_suffix('.ogg')
    sf.write(wav, take['samples'], take['rate'])
    subprocess.run(
        ['ffmpeg', '-loglevel', 'error', '-y', '-i', wav,
         '-ac', '1', '-c:a', 'libopus', '-b:a', '32k', '-application', 'audio',
         '-map_metadata', '-1', ogg], check=True)
    wav.unlink()


def main():
    part, parts, out = int(sys.argv[1]), int(sys.argv[2]), Path(sys.argv[3])
    only = set(sys.argv[4:])
    out.mkdir(parents=True, exist_ok=True)
    url = ('https://api.quran.com/api/v4/quran/translations/'
           f'{TRANSLATION}?fields=verse_key')
    request = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    verses = json.load(urllib.request.urlopen(request))['translations']
    assert len(verses) == 6236

    tts = load_tts()
    asr = sherpa_onnx.OfflineRecognizer.from_whisper(
        encoder=ASR + 'encoder.int8.onnx', decoder=ASR + 'decoder.int8.onnx',
        tokens=ASR + 'tokens.txt', language='id', num_threads=4)

    if only:
        verses = [verse for verse in verses if verse['verse_key'] in only]
        assert len(verses) == len(only)
    good = 0.98 if only else GOOD

    report = []
    for verse in verses[part::parts]:
        key = verse['verse_key']
        text = shown_text(verse['text'])
        spoken = spoken_text(text)
        best = None
        for attempt, (steps, speed) in enumerate(ATTEMPTS):
            take = record(tts, asr, spoken, steps, speed)
            if best is None or take['score'] > best['score']:
                best, kept = take, attempt
            if take['score'] >= good:
                break
        surah, ayah = map(int, key.split(':'))
        save(best, out / f'{surah:03}{ayah:03}')
        report.append(dict(
            key=key, text=text, spoken=spoken, score=round(best['score'], 4),
            heard=best['heard'], attempt=kept,
            seconds=round(len(best['samples']) / best['rate'], 2)))
        print(key, report[-1]['score'], kept, flush=True)

    (out / f'laporan-{part}.json').write_text(
        json.dumps(report, ensure_ascii=False), encoding='utf-8')


if __name__ == '__main__':
    main()
