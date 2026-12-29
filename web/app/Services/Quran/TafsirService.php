<?php

namespace App\Services\Quran;

use App\Exceptions\TafsirNotFoundException;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Support\Facades\Cache;
use RuntimeException;

/**
 * Tafsir per ayat dari kitab pilihan di config/tafsir.php, dengan bentuk
 * seragam untuk semua penyedia.
 */
class TafsirService
{
    private const SOURCES = [
        'quran_foundation' => ['name' => 'Quran Foundation', 'url' => 'https://quran.foundation'],
        'quranenc' => ['name' => 'QuranEnc.com', 'url' => 'https://quranenc.com'],
    ];

    public function __construct(
        private readonly QuranFoundationService $quran,
        private readonly QuranEncService $quranEnc,
        private readonly TafsirContentNormalizer $normalizer
    ) {}

    public function kitabs(): array
    {
        return array_map(
            fn (string $id, array $kitab) => $this->describe($id, $kitab),
            array_keys(config('tafsir.kitabs')),
            array_values(config('tafsir.kitabs'))
        );
    }

    public function verse(string $id, VerseKey $verse): array
    {
        $kitab = config('tafsir.kitabs')[$id]
            ?? throw new TafsirNotFoundException('Kitab tafsir tidak ditemukan.');

        $content = $kitab['provider'] === 'quranenc'
            ? $this->fromQuranEnc($kitab, $verse)
            : $this->fromQuranFoundation($kitab, $verse);

        return [
            'kitab' => $this->describe($id, $kitab),
            'verse_key' => "{$verse->chapter}:{$verse->verse}",
            ...$content,
        ];
    }

    private function describe(string $id, array $kitab): array
    {
        return [
            'id' => $id,
            'name' => $kitab['name'],
            'author' => $kitab['author'],
            'language' => $kitab['language'],
            'source' => self::SOURCES[$kitab['provider']],
        ];
    }

    /**
     * Isi QuranEnc berupa teks biasa dan tidak boleh diubah: hanya dibagi
     * menjadi paragraf pada baris barunya.
     */
    private function fromQuranEnc(array $kitab, VerseKey $verse): array
    {
        $item = $this->quranEnc
            ->chapter($kitab['resource'], $kitab['version'], $verse->chapter)[$verse->verse] ?? null;

        if (blank($item['text'] ?? null)) {
            throw $this->unavailable();
        }

        return [
            'version' => $kitab['version'],
            'covers' => $this->covers([$verse->verse]),
            'blocks' => array_map(
                fn (string $line) => ['type' => 'paragraph', 'text' => $line],
                preg_split('/\s*\R\s*/u', $item['text'])
            ),
            'footnotes' => $item['footnotes'] ?: null,
        ];
    }

    /**
     * Memakai tafsirs/{id}/by_ayah, bukan parameter `tafsirs` di endpoint ayat:
     * tafsir yang membahas beberapa ayat sekaligus hanya lengkap di sini.
     */
    private function fromQuranFoundation(array $kitab, VerseKey $verse): array
    {
        $key = "{$verse->chapter}:{$verse->verse}";

        return Cache::remember(
            $this->quran->cacheKey("quran:tafsir:v1:{$kitab['resource']}:{$key}"),
            now()->addDays(30),
            function () use ($kitab, $verse, $key) {
                try {
                    $tafsir = $this->quran
                        ->get("tafsirs/{$kitab['resource']}/by_ayah/{$key}")['tafsir'] ?? [];
                } catch (RuntimeException $error) {
                    throw $error->getCode() === 404 ? $this->unavailable() : $error;
                }

                if (($tafsir['slug'] ?? $kitab['slug']) !== $kitab['slug']) {
                    throw new RuntimeException(
                        "Tafsir {$kitab['resource']} di provider bukan lagi {$kitab['slug']}."
                    );
                }

                $blocks = $this->normalizer->normalize($tafsir['text'] ?? null)['blocks'];

                if ($blocks === []) {
                    throw $this->unavailable();
                }

                $verses = array_map(
                    fn (string $key) => (int) (explode(':', $key)[1] ?? 0),
                    array_keys($tafsir['verses'] ?? [])
                );

                return [
                    'version' => null,
                    'covers' => $this->covers($verses ?: [$verse->verse]),
                    'blocks' => $blocks,
                    'footnotes' => null,
                ];
            }
        );
    }

    /** Ayat-ayat yang dibahas bersama dalam satu tafsir. */
    private function covers(array $verses): array
    {
        return ['from' => min($verses), 'to' => max($verses)];
    }

    private function unavailable(): TafsirNotFoundException
    {
        return new TafsirNotFoundException('Tafsir ayat ini belum tersedia di kitab ini.');
    }
}
