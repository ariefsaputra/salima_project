<?php

namespace App\Services\Quran\Words;

/**
 * Nama golongan kata dalam bahasa Indonesia untuk satu bagian kata.
 */
final class SegmentLabel
{
    private const TAGS = [
        'N' => 'Kata benda (isim)',
        'PN' => 'Nama',
        'ADJ' => 'Kata sifat',
        'IMPN' => 'Kata benda bermakna perintah (isim fi\'il)',
        'PRON' => 'Kata ganti (dhamir)',
        'DEM' => 'Kata tunjuk (isim isyarah)',
        'REL' => 'Kata penghubung (isim maushul)',
        'T' => 'Keterangan waktu',
        'LOC' => 'Keterangan tempat',
        'V' => 'Kata kerja (fi\'il)',
        'P' => 'Kata depan (huruf jar)',
        'DET' => 'Kata sandang (al)',
        'CONJ' => 'Kata sambung (\'athaf)',
        'REM' => 'Kata sambung awal kalimat (isti\'naf)',
        'CIRC' => 'Kata sambung keadaan (hal)',
        'RSLT' => 'Penanda jawaban syarat',
        'CAUS' => 'Penanda sebab',
        'SUP' => 'Partikel tambahan',
        'SUB' => 'Kata sambung anak kalimat',
        'NEG' => 'Kata penyangkal',
        'PRO' => 'Kata larangan',
        'INTG' => 'Kata tanya',
        'VOC' => 'Kata panggilan',
        'COND' => 'Kata syarat',
        'EMPH' => 'Penegas',
        'CERT' => 'Penegas (qad)',
        'ACC' => 'Partikel inna dan sejenisnya',
        'FUT' => 'Penanda waktu mendatang',
        'PRP' => 'Penanda tujuan',
        'IMPV' => 'Lam perintah',
        'RES' => 'Pengecualian',
        'EXP' => 'Pengecualian',
        'INL' => 'Huruf pembuka surah',
    ];

    private const PERSONS = [
        '1' => 'orang pertama',
        '2' => 'orang kedua',
        '3' => 'orang ketiga',
    ];

    private const NUMBERS = ['S' => 'tunggal', 'D' => 'berdua', 'P' => 'jamak'];

    public static function for(string $tag, array $features): string
    {
        if ($tag === 'V') {
            return match (true) {
                in_array('PERF', $features, true) => 'Kata kerja lampau (madhi)',
                in_array('IMPF', $features, true) => 'Kata kerja kini atau nanti (mudhari\')',
                in_array('IMPV', $features, true) => 'Kata kerja perintah (amr)',
                default => self::TAGS['V'],
            };
        }

        if ($tag === 'PRON') {
            foreach ($features as $feature) {
                if (preg_match('/^(?:PRON:)?([123])[MF]?([SDP])$/', $feature, $match)) {
                    return 'Kata ganti ' . self::PERSONS[$match[1]] . ' ' . self::NUMBERS[$match[2]];
                }
            }
        }

        return self::TAGS[$tag] ?? 'Partikel';
    }
}
