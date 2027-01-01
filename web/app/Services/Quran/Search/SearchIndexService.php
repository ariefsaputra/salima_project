<?php

namespace App\Services\Quran\Search;

use App\Services\Quran\Foundation\QuranFoundationService;
use App\Services\Quran\TranslationRevisions;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Membangun indeks pencarian dari Content API, karena Search API provider
 * memerlukan scope "search" yang tidak dimiliki client Salima.
 */
class SearchIndexService
{
    private const CHAPTERS = 114;

    public function __construct(
        private readonly QuranFoundationService $quran,
        private readonly SearchTextNormalizer $normalizer,
        private readonly TranslationRevisions $revisions
    ) {}

    /**
     * @param  callable(int $done, int $total): void|null  $progress
     */
    public function sync(?callable $progress = null): array
    {
        $resourceIds = $this->translationIds();
        $chapters = $this->quran->get('chapters', ['language' => 'id'])['chapters'] ?? [];

        if ($chapters === []) {
            throw new RuntimeException('Daftar surah dari provider kosong.');
        }

        $chapterRows = [];
        $verseRows = [];
        $translationRows = [];

        foreach ($chapters as $chapter) {
            $chapterRows[] = [
                'id' => $chapter['id'],
                'name_simple' => $chapter['name_simple'],
                'name_arabic' => $chapter['name_arabic'],
                'translated_name' => $chapter['translated_name']['name'] ?? null,
                'revelation_place' => $chapter['revelation_place'] ?? null,
                'verses_count' => $chapter['verses_count'],
            ];

            foreach ($this->verses($chapter['id'], $resourceIds) as $verse) {
                $verseRows[] = [
                    'id' => $verse['id'],
                    'chapter_id' => $chapter['id'],
                    'verse_number' => $verse['verse_number'],
                    // Halaman Mushaf QCF V2, bukan page_number milik ayat.
                    'page_number' => $verse['words'][0]['v2_page'] ?? null,
                    'text_qpc_hafs' => $verse['text_qpc_hafs'],
                    // Beberapa ejaan, supaya teks yang diketik biasa maupun
                    // yang disalin dari aplikasi sama-sama ditemukan.
                    'search_text' => $this->normalizer->index(
                        $verse['text_imlaei_simple'],
                        $verse['text_uthmani_simple'],
                        $verse['text_qpc_hafs']
                    ),
                ];

                foreach ($verse['translations'] ?? [] as $translation) {
                    $text = $this->normalizer->plainText($translation['text']);
                    $revision = $this->revisions->find(
                        $translation['resource_id'],
                        "{$chapter['id']}:{$verse['verse_number']}"
                    );

                    $translationRows[] = [
                        'resource_id' => $translation['resource_id'],
                        'verse_id' => $verse['id'],
                        'text' => $text,
                        // Aplikasi lama masih menampilkan teks aslinya.
                        'search_text' => $this->normalizer->index(
                            ...array_filter([$revision['text'] ?? null, $text])
                        ),
                    ];
                }
            }

            $progress && $progress(count($chapterRows), count($chapters));
        }

        // Indeks lama baru diganti setelah semua data berhasil diambil.
        DB::transaction(function () use ($chapterRows, $verseRows, $translationRows) {
            foreach ([
                'quran_search_chapters' => $chapterRows,
                'quran_search_verses' => $verseRows,
                'quran_search_translations' => $translationRows,
            ] as $table => $rows) {
                DB::table($table)->delete();

                foreach (array_chunk($rows, 200) as $chunk) {
                    DB::table($table)->insert($chunk);
                }
            }
        });

        return $this->status();
    }

    /**
     * True jika indeks kosong, atau terjemahan dan penggantinya berbeda dari konfigurasi.
     */
    public function isOutdated(): bool
    {
        $indexed = DB::table('quran_search_translations')->distinct()->pluck('resource_id')->all();
        $configured = config('services.quran_foundation.search_translations');

        return array_diff($configured, $indexed) !== []
            || array_diff($indexed, $configured) !== []
            || $this->hasOutdatedRevision();
    }

    private function hasOutdatedRevision(): bool
    {
        $replacements = config('quran_translation.replacements');

        return DB::table('quran_search_translations as t')
            ->join('quran_search_verses as v', 'v.id', '=', 't.verse_id')
            ->where('t.resource_id', config('quran_translation.resource_id'))
            ->whereIn('v.chapter_id', array_map(fn (string $key) => (int) $key, array_keys($replacements)))
            ->get(['v.chapter_id', 'v.verse_number', 't.search_text'])
            ->contains(function (object $row) use ($replacements) {
                $text = $replacements["{$row->chapter_id}:{$row->verse_number}"]['text'] ?? null;

                return $text !== null
                    && ! str_contains($row->search_text, $this->normalizer->index($text));
            });
    }

    public function status(): array
    {
        $chapters = DB::table('quran_search_chapters')->count();
        $verses = DB::table('quran_search_verses')->count();

        return [
            'sync_status' => match (true) {
                $verses === 0 => 'empty',
                $chapters >= self::CHAPTERS
                    && $verses >= (int) DB::table('quran_search_chapters')->sum('verses_count') => 'complete',
                default => 'partial',
            },
            'chapters_count' => self::CHAPTERS,
            'synced_chapters_count' => $chapters,
            'synced_verses_count' => $verses,
        ];
    }

    /**
     * ID terjemahan dari konfigurasi, dipastikan ada di katalog provider.
     */
    private function translationIds(): array
    {
        $ids = config('services.quran_foundation.search_translations');
        $available = array_column(
            $this->quran->get('resources/translations')['translations'] ?? [],
            'id'
        );
        $missing = array_diff($ids, $available);

        if ($missing !== []) {
            throw new RuntimeException(
                'Terjemahan tidak ada di katalog provider: ' . implode(', ', $missing)
            );
        }

        return $ids;
    }

    private function verses(int $chapter, array $resourceIds): array
    {
        return $this->quran->getAllVerses("verses/by_chapter/{$chapter}", [
            'mushaf' => 1,
            'words' => 'true',
            'word_fields' => 'v2_page',
            'fields' => 'text_imlaei_simple,text_uthmani_simple,text_qpc_hafs',
            'translations' => implode(',', $resourceIds),
        ])['verses'] ?? [];
    }
}
