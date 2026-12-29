<?php

namespace App\Services\Quran;

use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Support\Facades\Cache;

/**
 * Katalog resource Quran Foundation (terjemahan, tafsir, qari, bahasa).
 */
class QuranResourceCatalog
{
    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    public function get(string $resource): array
    {
        return Cache::remember(
            $this->quran->cacheKey("salima.quran.resources.{$resource}"),
            now()->addHours(24),
            fn () => $this->quran->get("resources/{$resource}")
        );
    }
}
