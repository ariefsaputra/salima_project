<?php

namespace App\Rules;

use App\Services\Quran\VerseKey;
use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

class ExistingVerseKey implements ValidationRule
{
    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (VerseKey::tryParse($value) === null) {
            $fail('Ayat tidak ditemukan. Contoh verse key: 2:255.');
        }
    }
}
