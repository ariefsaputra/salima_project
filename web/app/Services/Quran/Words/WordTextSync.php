<?php

namespace App\Services\Quran\Words;

use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Menyimpan teks dan arti semua kata. Kata seakar tersebar di ratusan ayat,
 * jadi tidak mungkin diambil satu per satu dari provider saat diminta.
 */
class WordTextSync
{
    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    public function isComplete(): bool
    {
        return DB::table('quran_word_texts')->count() === WordImporter::TOTAL;
    }

    /**
     * @param  callable(int $done, int $total): void|null  $progress
     */
    public function sync(?callable $progress = null): int
    {
        $chapters = array_column($this->quran->get('chapters', ['language' => 'id'])['chapters'] ?? [], 'id');
        $rows = [];

        foreach ($chapters as $index => $chapter) {
            array_push($rows, ...$this->chapter($chapter));
            $progress && $progress($index + 1, count($chapters));
        }

        if ($rows === []) {
            throw new RuntimeException('Provider tidak mengirim kata.');
        }

        // Data lama baru diganti setelah semua kata berhasil diambil.
        DB::transaction(function () use ($rows) {
            DB::table('quran_word_texts')->delete();

            foreach (array_chunk($rows, 500) as $chunk) {
                DB::table('quran_word_texts')->insert($chunk);
            }
        });

        return count($rows);
    }

    private function chapter(int $chapter): array
    {
        $verses = $this->quran->getAllVerses("verses/by_chapter/{$chapter}", [
            'language' => 'id',
            'mushaf' => 1,
            'words' => 'true',
            'word_fields' => 'text_qpc_hafs,v2_page',
        ])['verses'] ?? [];
        $counts = DB::table('quran_words')
            ->where('chapter_id', $chapter)
            ->pluck('verse_number')
            ->countBy();
        $rows = [];

        foreach ($verses as $verse) {
            $number = (int) explode(':', $verse['verse_key'])[1];
            $words = ProviderWords::normalize($verse['words'] ?? []);
            $pages = array_column($verse['words'] ?? [], 'v2_page', 'position');

            // Nomor kata yang tidak sejajar akan menampilkan arti milik kata lain.
            if ($counts->has($number) && $counts[$number] !== count($words)) {
                throw new RuntimeException("Jumlah kata {$verse['verse_key']} di provider dan korpus berbeda.");
            }

            foreach ($words as $word) {
                $rows[] = [
                    'chapter_id' => $chapter,
                    'verse_number' => $number,
                    'position' => $word['position'],
                    'page_number' => $pages[$word['position']] ?? null,
                    'text' => $word['text'],
                    'meaning' => $word['meaning'],
                ];
            }
        }

        return $rows;
    }
}
