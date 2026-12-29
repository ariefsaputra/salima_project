<?php

namespace App\Services\Quran\Search;

use Normalizer;

/**
 * Menyamakan ejaan teks indeks dan kata kunci. Hasilnya hanya untuk pencocokan,
 * tidak pernah ditampilkan, sehingga teks Quran yang asli tidak berubah.
 */
class SearchTextNormalizer
{
    private const LETTERS = [
        'ٱ' => 'ا',
        'ى' => 'ي',
        'ی' => 'ي',
        'ک' => 'ك',
        'ة' => 'ه',
    ];

    public function normalize(string $text): string
    {
        // NFKD memisahkan harakat, hamza, dan aksen dari huruf dasarnya (أ, ؤ, é),
        // lalu semuanya dibuang sebagai \p{Mn}. \p{Lm} mencakup tatweel.
        $text = Normalizer::normalize($text, Normalizer::FORM_KD) ?: '';
        $text = preg_replace("/[\p{Mn}\p{Lm}'’‘`]+/u", '', $text);
        $text = strtr(mb_strtolower($text), self::LETTERS);

        return trim(preg_replace('/[^\p{L}\p{N}]+/u', ' ', $text));
    }

    /**
     * Bentuk yang disimpan di indeks. Spasi di tepi menandai batas kata, dan "|"
     * mencegah frasa cocok melintasi dua versi teks.
     */
    public function index(string ...$texts): string
    {
        $texts = array_unique(array_map($this->normalize(...), $texts));

        return ' ' . implode(' | ', $texts) . ' ';
    }

    /**
     * Buang catatan kaki beserta nomornya, lalu sisa HTML.
     */
    public function plainText(string $html): string
    {
        $text = preg_replace('#<sup\b[^>]*>.*?</sup>#is', '', $html);
        $text = html_entity_decode(strip_tags($text), ENT_QUOTES | ENT_HTML5, 'UTF-8');

        return trim(preg_replace('/\s+/u', ' ', $text));
    }
}
