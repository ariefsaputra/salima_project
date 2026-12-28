<?php

namespace App\Services\Quran;

use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Support\Facades\Cache;
use Throwable;

class TafsirResponseFormatter
{
    public function __construct(
        private TafsirContentNormalizer $normalizer,
        private QuranFoundationService $quran
    ) {}

    /**
     * Format seluruh tafsir dalam satu ayat.
     */
    public function formatVerse(array $verse): array
    {
        if (
            !isset($verse['tafsirs']) ||
            !is_array($verse['tafsirs'])
        ) {
            $verse['tafsirs'] = [];
            return $verse;
        }

        $catalog = $this->getTafsirCatalog();

        $verse['tafsirs'] = array_map(
            fn (array $tafsir) => $this->formatTafsir(
                $tafsir,
                $catalog
            ),
            $verse['tafsirs']
        );

        return $verse;
    }

    /**
     * Format satu konten tafsir.
     */
    public function formatTafsir(
        array $tafsir,
        array $catalog = []
    ): array {
        $html = $tafsir['text'] ?? '';

        $normalized = $this->normalizer->normalize($html);

        $resourceId = $tafsir['resource_id'] ?? null;

        $resource = $resourceId !== null
            ? ($catalog[(int) $resourceId] ?? null)
            : null;

        return [
            'id' => $tafsir['id'] ?? null,
            'resource_id' => $resourceId,
            'resource' => $resource,
            'content_type' => 'structured',
            'blocks' => $normalized['blocks'],
            'plain_text' => $normalized['plain_text'],
        ];
    }

    /**
     * Format daftar ayat.
     */
    public function formatVerses(array $verses): array
    {
        $catalog = $this->getTafsirCatalog();

        return array_map(
            fn (array $verse) => $this->formatVerseWithCatalog(
                $verse,
                $catalog
            ),
            $verses
        );
    }

    /**
     * Format ayat menggunakan katalog yang sudah tersedia.
     */
    private function formatVerseWithCatalog(
        array $verse,
        array $catalog
    ): array {
        if (
            !isset($verse['tafsirs']) ||
            !is_array($verse['tafsirs'])
        ) {
            $verse['tafsirs'] = [];
            return $verse;
        }

        $verse['tafsirs'] = array_map(
            fn (array $tafsir) => $this->formatTafsir(
                $tafsir,
                $catalog
            ),
            $verse['tafsirs']
        );

        return $verse;
    }

    /**
     * Ambil katalog tafsir dari cache atau provider.
     *
     * Menggunakan cache key yang sama dengan ResourceController.
     */
    private function getTafsirCatalog(): array
    {
        try {
            $data = Cache::remember(
                $this->quran->cacheKey('salima.quran.resources.tafsirs'),
                now()->addHours(24),
                fn () => $this->quran->get('resources/tafsirs')
            );

            $items = $data['tafsirs'] ?? [];

            $catalog = [];

            foreach ($items as $item) {
                if (!isset($item['id'])) {
                    continue;
                }

                $languageName = strtolower(
                    $item['language_name'] ?? ''
                );

                $catalog[(int) $item['id']] = [
                    'id' => (int) $item['id'],
                    'name' => $item['name'] ?? null,
                    'slug' => $item['slug'] ?? null,
                    'language' => $this->languageCode(
                        $languageName
                    ),
                    'language_name' => $languageName ?: null,
                ];
            }

            return $catalog;

        } catch (Throwable $error) {
            report($error);

            // Kegagalan metadata tidak boleh menggagalkan
            // respons utama ayat dan tafsir.
            return [];
        }
    }

    /**
     * Konversi nama bahasa provider ke kode ISO.
     */
    private function languageCode(string $language): ?string
    {
        return [
            'indonesian' => 'id',
            'english' => 'en',
            'arabic' => 'ar',
            'malay' => 'ms',
        ][$language] ?? null;
    }
}
