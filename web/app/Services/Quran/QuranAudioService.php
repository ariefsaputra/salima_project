<?php

namespace App\Services\Quran;

use App\Exceptions\AudioNotFoundException;
use App\Services\Quran\Foundation\QuranFoundationService;
use App\Services\Quran\Foundation\RecitationSyncService;
use Illuminate\Support\Facades\Cache;
use RuntimeException;

/**
 * Audio murottal dari Quran Foundation, dengan satuan dan bentuk seragam.
 *
 * ID audio surah berasal dari katalog chapter_reciters, sedangkan ID audio
 * per ayat dari katalog recitations. Keduanya tidak dapat dipertukarkan.
 */
class QuranAudioService
{
    private const VERSE_FIELDS = 'duration,format,segments,url,verse_key';

    // Surah terpanjang berisi 286 ayat. Bila provider membatasi per_page,
    // sisanya tetap diambil lewat next_page.
    private const VERSES_PER_PAGE = 300;

    private const CACHE_DAYS = 7;

    public function __construct(
        private readonly QuranFoundationService $quran,
        private readonly QuranResourceCatalog $catalog,
        private readonly RecitationSyncService $sync
    ) {}

    public function chapter(int $reciterId, int $chapter): array
    {
        $reciter = $this->chapterReciter($reciterId);

        $audio = $this->remember("chapter:{$reciterId}:{$chapter}", function () use ($reciterId, $chapter) {
            $file = $this->fetch(
                "chapter_recitations/{$reciterId}/{$chapter}",
                ['segments' => 'true']
            )['audio_file'] ?? [];

            $url = $this->audioUrl($file['audio_url'] ?? null)
                ?? throw $this->unavailable();

            return [
                'audio_url' => $url,
                'format' => ($file['format'] ?? null) ?: null,
                'file_size' => isset($file['file_size']) ? (int) $file['file_size'] : null,
                'duration_ms' => $this->positive($file['duration'] ?? null),
                'timestamps' => array_map(fn (array $item) => [
                    'verse_key' => $item['verse_key'] ?? null,
                    'start_ms' => $this->integer($item['timestamp_from'] ?? null),
                    'end_ms' => $this->integer($item['timestamp_to'] ?? null),
                    'segments' => $this->chapterSegments($item['segments'] ?? null),
                ], $file['timestamps'] ?? []),
            ];
        });

        return ['reciter' => $reciter, 'chapter' => $chapter, ...$audio];
    }

    public function verse(int $recitationId, string $verseKey): array
    {
        $reciter = $this->recitation($recitationId);

        $audio = $this->remember("verse:{$recitationId}:{$verseKey}", function () use ($recitationId, $verseKey) {
            $file = $this->fetch(
                "recitations/{$recitationId}/by_ayah/{$verseKey}",
                ['fields' => self::VERSE_FIELDS]
            )['audio_files'][0] ?? [];

            $audio = $this->verseAudio($file);

            return $audio['audio_url'] === null ? throw $this->unavailable() : $audio;
        });

        return ['reciter' => $reciter, ...$audio];
    }

    /**
     * Audio seluruh ayat dalam satu surah, berurutan, untuk pemutaran beruntun.
     */
    public function chapterVerses(int $recitationId, int $chapter): array
    {
        $reciter = $this->recitation($recitationId);

        $verses = $this->remember("chapter-verses:{$recitationId}:{$chapter}", function () use ($recitationId, $chapter) {
            $files = [];
            $page = 1;

            do {
                $response = $this->fetch("recitations/{$recitationId}/by_chapter/{$chapter}", [
                    'fields' => self::VERSE_FIELDS,
                    'page' => $page,
                    'per_page' => self::VERSES_PER_PAGE,
                ]);
                $files = array_merge($files, $response['audio_files'] ?? []);

                $nextPage = (int) ($response['pagination']['next_page'] ?? 0);
                $hasMore = $nextPage > $page;
                $page = $nextPage;
            } while ($hasMore);

            return $files === []
                ? throw $this->unavailable()
                : array_map($this->verseAudio(...), $files);
        });

        return ['reciter' => $reciter, 'chapter' => $chapter, 'verses' => $verses];
    }

    /**
     * Berkas satu surah yang boleh disimpan di HP. Daftar kosong berarti HP harus
     * menghapus unduhannya, jadi tidak dijawab sebagai kesalahan.
     */
    public function downloads(int $recitationId, int $chapter): array
    {
        $files = config('services.quran_foundation.audio_downloads')
            ? $this->sync->files($recitationId)
            : [];
        $verses = [];

        foreach ($files as $verseKey => $url) {
            [$surah, $verse] = array_map('intval', explode(':', $verseKey));

            if ($surah === $chapter) {
                $verses[$verse] = ['verse_key' => $verseKey, 'audio_url' => $this->audioUrl($url)];
            }
        }

        ksort($verses);

        return [
            'recitation_id' => $recitationId,
            'chapter' => $chapter,
            'verses' => array_values($verses),
        ];
    }

    private function chapterReciter(int $id): array
    {
        $item = $this->find($this->catalog->get('chapter_reciters')['reciters'] ?? null, $id);

        return [
            'id' => $id,
            'name' => $item['name'] ?? null,
            'style' => $item['style']['name'] ?? null,
        ];
    }

    private function recitation(int $id): array
    {
        $item = $this->find($this->catalog->get('recitations')['recitations'] ?? null, $id);

        return [
            'id' => $id,
            'name' => $item['reciter_name'] ?? null,
            'style' => $item['style'] ?? null,
        ];
    }

    private function find(?array $items, int $id): array
    {
        if ($items === null) {
            throw new RuntimeException('Bentuk katalog qari dari provider tidak dikenali.');
        }

        foreach ($items as $item) {
            if (($item['id'] ?? null) === $id) {
                return $item;
            }
        }

        throw new AudioNotFoundException('Qari tidak ditemukan.');
    }

    private function remember(string $key, callable $fetch): array
    {
        return Cache::remember(
            $this->quran->cacheKey("quran:audio:v1:{$key}"),
            now()->addDays(self::CACHE_DAYS),
            $fetch
        );
    }

    /**
     * ID qari sudah dicek ke katalog, jadi 404 berarti audionya belum tersedia.
     */
    private function fetch(string $endpoint, array $params): array
    {
        try {
            return $this->quran->get($endpoint, $params);
        } catch (RuntimeException $error) {
            throw $error->getCode() === 404 ? $this->unavailable() : $error;
        }
    }

    private function unavailable(): AudioNotFoundException
    {
        return new AudioNotFoundException('Audio belum tersedia.');
    }

    private function verseAudio(array $file): array
    {
        $seconds = $this->positive($file['duration'] ?? null);

        return [
            'verse_key' => $file['verse_key'] ?? null,
            'audio_url' => $this->audioUrl($file['url'] ?? null),
            'format' => ($file['format'] ?? null) ?: null,
            // Provider hanya memberi detik bulat untuk audio per ayat.
            'duration_ms' => $seconds === null ? null : $seconds * 1000,
            'segments' => $this->verseSegments($file['segments'] ?? null),
        ];
    }

    /**
     * URL provider bisa absolut, protocol-relative, atau relatif.
     */
    private function audioUrl(?string $url): ?string
    {
        return match (true) {
            $url === null || $url === '' => null,
            preg_match('#^https?://#i', $url) === 1 => $url,
            str_starts_with($url, '//') => 'https:' . $url,
            default => rtrim(config('services.quran_foundation.verse_audio_base_url'), '/')
                . '/' . ltrim($url, '/'),
        };
    }

    /**
     * Provider: [kata, mulai, selesai], kata dihitung dari 1.
     */
    private function chapterSegments(?array $segments): array
    {
        return $this->segments($segments, 3, fn (array $s) => [
            'word_from' => $s[0],
            'word_to' => $s[0],
            'start_ms' => $s[1],
            'end_ms' => $s[2],
        ]);
    }

    /**
     * Provider: [dari, sampai, mulai, selesai]. "Dari" dihitung dari 0 dan
     * "sampai" eksklusif, jadi kata pertama adalah [0, 1, ...].
     */
    private function verseSegments(?array $segments): array
    {
        return $this->segments($segments, 4, fn (array $s) => [
            'word_from' => $s[0] + 1,
            'word_to' => $s[1],
            'start_ms' => $s[2],
            'end_ms' => $s[3],
        ]);
    }

    /**
     * Segmen yang tidak lengkap atau tidak berdurasi dilewati, karena tidak bisa
     * dipakai untuk highlight kata. Sebagian qari mengirim angka string.
     */
    private function segments(?array $segments, int $size, callable $map): array
    {
        $valid = array_filter(
            $segments ?? [],
            fn ($segment) => is_array($segment)
                && count($segment) === $size
                && count(array_filter($segment, 'is_numeric')) === $size
        );

        $mapped = array_map(
            fn (array $segment) => $map(array_map('intval', array_values($segment))),
            $valid
        );

        return array_values(array_filter(
            $mapped,
            fn (array $segment) => $segment['end_ms'] > $segment['start_ms']
        ));
    }

    private function integer(mixed $value): ?int
    {
        return is_numeric($value) ? (int) $value : null;
    }

    private function positive(mixed $value): ?int
    {
        $value = $this->integer($value);

        return $value > 0 ? $value : null;
    }
}
