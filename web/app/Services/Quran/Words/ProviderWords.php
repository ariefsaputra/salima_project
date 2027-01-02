<?php

namespace App\Services\Quran\Words;

/**
 * Kata dari Quran Foundation dalam bentuk yang dikirim ke aplikasi.
 */
final class ProviderWords
{
    public const SOURCE = ['name' => 'Quran Foundation', 'url' => 'https://quran.foundation'];

    /** Kata provider tanpa nomor ayat. */
    public static function normalize(array $words): array
    {
        $words = array_filter($words, fn (array $word) => $word['char_type_name'] === 'word');

        return array_values(array_map(fn (array $word) => [
            'position' => $word['position'],
            'text' => $word['text_qpc_hafs'],
            'transliteration' => $word['transliteration']['text'] ?? null,
            // Provider beralih ke bahasa Inggris jika artinya tidak ada.
            'meaning' => ($word['translation']['language_name'] ?? null) === 'indonesian'
                ? $word['translation']['text']
                : null,
        ], $words));
    }

    /** Dipanggil setelah data disimpan, supaya perubahan daftar langsung berlaku. */
    public static function withoutTakwil(string $verseKey, array $word): array
    {
        $isHidden = in_array("{$verseKey}:{$word['position']}", config('quran_words.hidden_meanings'), true);

        return [
            ...$word,
            'meaning' => $isHidden ? null : $word['meaning'],
            'is_meaning_hidden' => $isHidden,
        ];
    }
}
