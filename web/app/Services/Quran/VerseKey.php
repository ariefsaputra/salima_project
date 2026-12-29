<?php

namespace App\Services\Quran;

/**
 * Acuan ayat "surah:ayat" yang pasti ada dalam mushaf Hafs (6236 ayat).
 *
 * Jumlah ayat disimpan di sini karena data PRELIVE hanya memuat sebagian surah,
 * sedangkan pengguna boleh menandai ayat mana pun.
 */
final readonly class VerseKey
{
    /** Indeks 0 = surah 1. */
    private const VERSES_COUNT = [
        7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
        112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
        54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
        14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
        29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
        11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
    ];

    private function __construct(
        public int $chapter,
        public int $verse
    ) {}

    public static function tryParse(mixed $value): ?self
    {
        if (! is_string($value)
            || ! preg_match('/\A([1-9][0-9]{0,2}):([1-9][0-9]{0,2})\z/', $value, $matches)) {
            return null;
        }

        [$chapter, $verse] = [(int) $matches[1], (int) $matches[2]];

        return $verse <= (self::VERSES_COUNT[$chapter - 1] ?? 0)
            ? new self($chapter, $verse)
            : null;
    }
}
