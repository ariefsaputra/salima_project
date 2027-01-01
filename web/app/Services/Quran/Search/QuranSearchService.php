<?php

namespace App\Services\Quran\Search;

use App\Services\Quran\TranslationRevisions;
use Illuminate\Database\Query\Builder;
use Illuminate\Pagination\LengthAwarePaginator;
use Illuminate\Support\Facades\DB;

class QuranSearchService
{
    private const MAX_CHAPTERS = 10;

    // Kata kunci sependek "al" cocok dengan hampir semua nama surah.
    private const MIN_CHAPTER_QUERY = 3;

    public function __construct(
        private readonly SearchTextNormalizer $normalizer,
        private readonly TranslationRevisions $revisions
    ) {}

    /**
     * Kata kunci berhuruf Arab dicari di teks Quran, selain itu di terjemahan.
     */
    public function search(string $query, int $translationId, ?int $chapter, int $page, int $perPage): array
    {
        $term = $this->normalizer->normalize($query);

        $verses = DB::table('quran_search_verses as v')
            ->leftJoin('quran_search_translations as t', fn ($join) => $join
                ->on('t.verse_id', '=', 'v.id')
                ->where('t.resource_id', $translationId))
            ->when($chapter, fn (Builder $q) => $q->where('v.chapter_id', $chapter));

        if (preg_match('/^\s*(\d{1,3})\s*:\s*(\d{1,3})\s*$/', $query, $key)) {
            $type = 'verse_key';
            $verses->where('v.chapter_id', (int) $key[1])->where('v.verse_number', (int) $key[2]);
        } else {
            $type = preg_match('/\p{Arabic}/u', $term) ? 'arabic' : 'translation';

            // Ayat yang disalin dari text_qpc_hafs diakhiri nomor ayat.
            $type === 'arabic'
                ? $this->match($verses, 'v.search_text', trim(preg_replace('/\s*\p{N}+/u', '', $term)))
                : $this->match($verses, 't.search_text', $term);
        }

        $result = $verses
            ->orderBy('v.id')
            ->paginate($perPage, [
                'v.chapter_id', 'v.verse_number', 'v.page_number', 'v.text_qpc_hafs', 't.text as translation',
            ], 'page', $page);

        return [
            'query' => $query,
            'match_type' => $type,
            'chapters' => $chapter || $type === 'verse_key' ? [] : $this->chapters($term),
            'verses' => array_map(fn (object $verse) => [
                'verse_key' => $this->verseKey($verse),
                'chapter_id' => $verse->chapter_id,
                'verse_number' => $verse->verse_number,
                'page_number' => $verse->page_number,
                'text_qpc_hafs' => $verse->text_qpc_hafs,
                'translation' => $verse->translation === null ? null : array_filter([
                    'resource_id' => $translationId,
                    'text' => $verse->translation,
                    'revision' => $this->revisions->find($translationId, $this->verseKey($verse)),
                ], fn (mixed $value) => $value !== null),
            ], $result->items()),
            'pagination' => $this->pagination($result),
        ];
    }

    private function verseKey(object $verse): string
    {
        return "{$verse->chapter_id}:{$verse->verse_number}";
    }

    public function hasTranslation(int $id): bool
    {
        return DB::table('quran_search_translations')->where('resource_id', $id)->exists();
    }

    /**
     * Semua kata harus ada. Urutan: frasa utuh, frasa di dalam kata, lalu sisanya.
     *
     * Term sudah dinormalisasi menjadi huruf, angka, dan spasi, sehingga tidak
     * mungkin memuat wildcard LIKE.
     */
    private function match(Builder $query, string $column, string $term): void
    {
        foreach (array_unique(explode(' ', $term)) as $word) {
            $query->where($column, 'like', "%{$word}%");
        }

        $query->orderByRaw(
            "case when {$column} like ? then 0 when {$column} like ? then 1 else 2 end",
            ["% {$term} %", "%{$term}%"]
        );
    }

    /**
     * Nama surah dicocokkan tanpa spasi, agar "yasin" menemukan "Ya-Sin".
     */
    private function chapters(string $term): array
    {
        $needle = $this->compact(preg_replace('/^(surah|surat|سوره) /u', '', $term));

        if (mb_strlen($needle) < self::MIN_CHAPTER_QUERY) {
            return [];
        }

        return DB::table('quran_search_chapters')
            ->orderBy('id')
            ->get()
            ->filter(fn (object $chapter) => array_any(
                [$chapter->name_simple, $chapter->name_arabic, $chapter->translated_name ?? ''],
                fn (string $name) => str_contains($this->compact($name), $needle)
            ))
            ->take(self::MAX_CHAPTERS)
            ->values()
            ->all();
    }

    private function compact(string $text): string
    {
        return str_replace(' ', '', $this->normalizer->normalize($text));
    }

    /**
     * Nama field sama dengan pagination dari provider.
     */
    private function pagination(LengthAwarePaginator $result): array
    {
        return [
            'per_page' => $result->perPage(),
            'current_page' => $result->currentPage(),
            'next_page' => $result->hasMorePages() ? $result->currentPage() + 1 : null,
            'total_pages' => $result->lastPage(),
            'total_records' => $result->total(),
        ];
    }
}
