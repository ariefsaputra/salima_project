<?php

namespace App\Console\Commands;

use App\Services\Quran\Words\WordImporter;
use App\Services\Quran\Words\WordTextSync;
use Illuminate\Console\Command;
use Throwable;

class SyncQuranWordTexts extends Command
{
    protected $signature = 'quran:word-texts-sync
        {--if-missing : Only when the word texts are not complete}';

    protected $description = 'Store the text and meaning of every Quran word from Quran Foundation';

    public function handle(WordTextSync $texts): int
    {
        if ($this->option('if-missing') && $texts->isComplete()) {
            $this->info('Teks dan arti kata sudah lengkap.');

            return self::SUCCESS;
        }

        try {
            $count = $texts->sync(
                fn (int $done, int $total) => $this->line("Surah {$done}/{$total} diambil.")
            );
        } catch (Throwable $error) {
            $this->error($error->getMessage());

            report($error);

            return self::FAILURE;
        }

        if ($texts->isComplete()) {
            $this->info("Teks dan arti lengkap: {$count} kata.");
        } else {
            $this->warn("Teks dan arti PARSIAL: {$count} dari " . WordImporter::TOTAL . ' kata.');
        }

        return self::SUCCESS;
    }
}
