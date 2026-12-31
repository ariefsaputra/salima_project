<?php

namespace App\Services\Quran\Words;

use Illuminate\Support\Facades\DB;
use RuntimeException;

class WordImporter
{
    /** Jumlah kata dalam mushaf Hafs menurut provider dan korpus. */
    public const TOTAL = 77429;

    public function __construct(
        private readonly CorpusReader $reader
    ) {}

    public function isComplete(): bool
    {
        return DB::table('quran_words')->count() === self::TOTAL;
    }

    public function import(int $expected = self::TOTAL): int
    {
        // Berkas yang rusak atau terpotong membatalkan semuanya, sehingga data
        // lama tetap ada.
        return DB::transaction(function () use ($expected) {
            DB::table('quran_words')->delete();

            $count = 0;
            $rows = [];

            foreach ($this->reader->words(config('quran_words.corpus_path')) as $word) {
                $rows[] = [...$word, 'segments' => json_encode($word['segments'], JSON_THROW_ON_ERROR)];
                $count++;

                if (count($rows) === 500) {
                    DB::table('quran_words')->insert($rows);
                    $rows = [];
                }
            }

            DB::table('quran_words')->insert($rows);

            if ($count !== $expected) {
                throw new RuntimeException("Korpus memuat {$count} kata, seharusnya {$expected}.");
            }

            return $count;
        });
    }
}
