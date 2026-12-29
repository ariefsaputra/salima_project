<?php

namespace App\Rules;

use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

/**
 * Waktu ISO 8601 yang wajib menyebut zona waktu.
 *
 * Tanpa zona, waktu lokal HP terbaca sebagai UTC dan urutan perubahan
 * antarperangkat menjadi salah. Di Flutter: DateTime.now().toUtc().toIso8601String().
 */
class ClientTimestamp implements ValidationRule
{
    private const PATTERN = '/\A(\d{4})-(\d{2})-(\d{2})T([01]\d|2[0-3]):[0-5]\d:[0-5]\d(\.\d{1,6})?(Z|[+-](0\d|1[0-4]):[0-5]\d)\z/';

    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (! is_string($value)
            || ! preg_match(self::PATTERN, $value, $matches)
            || (int) $matches[1] < 2000
            || ! checkdate((int) $matches[2], (int) $matches[3], (int) $matches[1])) {
            $fail('Waktu harus berformat ISO 8601 dengan zona waktu. Contoh: 2026-12-29T04:24:05Z.');
        }
    }
}
