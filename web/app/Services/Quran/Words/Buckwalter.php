<?php

namespace App\Services\Quran\Words;

use RuntimeException;

/**
 * Transliterasi Buckwalter yang diperluas, seperti yang dipakai Quranic Arabic
 * Corpus: http://corpus.quran.com/java/buckwalter.jsp
 */
final class Buckwalter
{
    private const LETTERS = [
        // Satu kata, 37:130:3, ditulis dengan spasi.
        ' ' => ' ',
        "'" => 'ء', '>' => 'أ', '&' => 'ؤ', '<' => 'إ', '}' => 'ئ', 'A' => 'ا',
        'b' => 'ب', 'p' => 'ة', 't' => 'ت', 'v' => 'ث', 'j' => 'ج', 'H' => 'ح',
        'x' => 'خ', 'd' => 'د', '*' => 'ذ', 'r' => 'ر', 'z' => 'ز', 's' => 'س',
        '$' => 'ش', 'S' => 'ص', 'D' => 'ض', 'T' => 'ط', 'Z' => 'ظ', 'E' => 'ع',
        'g' => 'غ', '_' => 'ـ', 'f' => 'ف', 'q' => 'ق', 'k' => 'ك', 'l' => 'ل',
        'm' => 'م', 'n' => 'ن', 'h' => 'ه', 'w' => 'و', 'Y' => 'ى', 'y' => 'ي',
        'F' => "\u{064B}", 'N' => "\u{064C}", 'K' => "\u{064D}", 'a' => "\u{064E}",
        'u' => "\u{064F}", 'i' => "\u{0650}", '~' => "\u{0651}", 'o' => "\u{0652}",
        '^' => "\u{0653}", '#' => "\u{0654}", '`' => "\u{0670}", '{' => 'ٱ',
        ':' => "\u{06DC}", '@' => "\u{06DF}", '"' => "\u{06E0}", '[' => "\u{06E2}",
        ';' => "\u{06E3}", ',' => "\u{06E5}", '.' => "\u{06E6}", '!' => "\u{06E8}",
        '-' => "\u{06EA}", '+' => "\u{06EB}", '%' => "\u{06EC}", ']' => "\u{06ED}",
    ];

    public static function toArabic(string $text): string
    {
        $arabic = '';

        foreach (str_split($text) as $letter) {
            $arabic .= self::LETTERS[$letter]
                ?? throw new RuntimeException("Huruf Buckwalter tidak dikenal: {$letter}");
        }

        return $arabic;
    }

    /** Huruf akar yang dipisah spasi, misalnya "س م و" untuk "smw". */
    public static function rootLetters(string $root): string
    {
        return implode(' ', mb_str_split(self::toArabic($root)));
    }
}
