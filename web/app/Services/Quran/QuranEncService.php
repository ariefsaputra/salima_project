<?php

namespace App\Services\Quran;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use RuntimeException;

/**
 * Tafsir dari QuranEnc.com, penyedia tambahan untuk bahasa yang belum ada di
 * Quran Foundation.
 *
 * Ketentuannya (quranenc.com/en/home/api): isi tidak diubah, sumber dan nomor
 * versinya disebutkan, dan selalu memakai versi terbaru. Versi terjemahan tafsir
 * tidak ada di translations/list, jadi dicatat di config/tafsir.php menurut
 * halaman kitabnya. Versi ikut menjadi cache key.
 */
class QuranEncService
{
    /**
     * @return array<int, array{text: string, footnotes: string}> per nomor ayat
     */
    public function chapter(string $key, string $version, int $chapter): array
    {
        return Cache::remember(
            "quranenc:chapter:v1:{$key}:{$version}:{$chapter}",
            now()->addDays(30),
            function () use ($key, $chapter) {
                $verses = [];

                foreach ($this->result("translation/sura/{$key}/{$chapter}") as $item) {
                    $verses[(int) $item['aya']] = [
                        'text' => trim((string) $item['translation']),
                        'footnotes' => trim((string) ($item['footnotes'] ?? '')),
                    ];
                }

                return $verses;
            }
        );
    }

    private function result(string $path): array
    {
        $items = Http::acceptJson()
            ->timeout(30)
            ->get(rtrim(config('tafsir.quranenc_base_url'), '/')."/api/v1/{$path}")
            ->throw()
            ->json('result');

        // Jawaban kosong tidak boleh tersimpan di cache sebagai "belum tersedia".
        return is_array($items) && $items !== []
            ? $items
            : throw new RuntimeException("Bentuk jawaban QuranEnc tidak dikenali: {$path}");
    }
}
