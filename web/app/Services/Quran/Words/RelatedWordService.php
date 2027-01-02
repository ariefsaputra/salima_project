<?php

namespace App\Services\Quran\Words;

use App\Services\Quran\VerseKey;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Kata lain di Al-Qur'an yang akarnya, atau juga bentuknya, sama dengan satu kata.
 */
class RelatedWordService
{
    /**
     * @param  'root'|'form'  $match
     * @return array|null Null jika katanya tidak ada atau tidak punya akar.
     */
    public function find(VerseKey $verse, int $position, string $match, int $page, int $perPage): ?array
    {
        $word = DB::table('quran_words')->where([
            'chapter_id' => $verse->chapter,
            'verse_number' => $verse->verse,
            'position' => $position,
        ])->first();

        if ($word?->root === null) {
            return null;
        }

        $form = $this->form($word->segments);
        $sameRoot = DB::table('quran_words')
            ->where('root', $word->root)
            ->orderBy('chapter_id')->orderBy('verse_number')->orderBy('position')
            ->get()
            // Collation MySQL menganggap "s" dan "S" sama, padahal di Buckwalter
            // keduanya huruf yang berbeda.
            ->where('root', '===', $word->root)
            ->values();
        $sameForm = $sameRoot
            ->filter(fn (object $row) => $this->form($row->segments) === $form)
            ->values();

        $found = $match === 'form' ? $sameForm : $sameRoot;
        $lastPage = max(1, (int) ceil($found->count() / $perPage));

        return [
            'verse_key' => "{$verse->chapter}:{$verse->verse}",
            'position' => $position,
            'root' => ['letters' => Buckwalter::rootLetters($word->root)],
            'match' => $match,
            'counts' => ['root' => $sameRoot->count(), 'form' => $sameForm->count()],
            'words' => $this->withTexts($found->forPage($page, $perPage)),
            'pagination' => [
                'per_page' => $perPage,
                'current_page' => $page,
                'next_page' => $page < $lastPage ? $page + 1 : null,
                'total_pages' => $lastPage,
                'total_records' => $found->count(),
            ],
            'sources' => [
                'meaning' => ProviderWords::SOURCE,
                'composition' => config('quran_words.source'),
                'composition_text' => config('quran_words.text_source'),
            ],
        ];
    }

    private function withTexts(Collection $words): array
    {
        $key = fn (object $row) => "{$row->chapter_id}:{$row->verse_number}:{$row->position}";
        $texts = DB::table('quran_word_texts')
            ->whereIn('chapter_id', $words->pluck('chapter_id')->unique())
            ->whereIn('verse_number', $words->pluck('verse_number')->unique())
            ->whereIn('position', $words->pluck('position')->unique())
            ->get()
            ->keyBy($key);

        // Kata tetap didaftar walaupun teksnya belum disinkronkan, supaya daftar
        // yang tidak lengkap tidak terlihat lengkap.
        return $words->map(function (object $row) use ($key, $texts) {
            $text = $texts->get($key($row));
            $verseKey = "{$row->chapter_id}:{$row->verse_number}";

            return ProviderWords::withoutTakwil($verseKey, [
                'verse_key' => $verseKey,
                'chapter_id' => $row->chapter_id,
                'verse_number' => $row->verse_number,
                'position' => $row->position,
                'page_number' => $text?->page_number,
                'text' => $text?->text,
                'meaning' => $text?->meaning,
            ]);
        })->values()->all();
    }

    /**
     * Ejaan kata tanpa tanda yang hanya berubah karena kata di sebelahnya: mad,
     * iqlab, shilah, tanda waqaf, dan tasydid idgham di huruf pertama.
     */
    private function form(string $json): string
    {
        $form = implode('', array_column(json_decode($json, true, flags: JSON_THROW_ON_ERROR), 'form'));

        return preg_replace('/^([^{])~/', '$1', str_replace(['[', ']', ';', ',', '.', '^', ':'], '', $form));
    }
}
