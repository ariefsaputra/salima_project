<?php

namespace App\Console\Commands;

use App\Services\Quran\Search\SearchIndexService;
use Illuminate\Console\Command;
use Throwable;

class SyncQuranSearch extends Command
{
    protected $signature = 'quran:search-sync
        {--if-outdated : Only when the index is empty or its translations differ from the config}';

    protected $description = 'Build the Quran search index from Quran Foundation';

    public function handle(SearchIndexService $index): int
    {
        if ($this->option('if-outdated') && ! $index->isOutdated()) {
            $this->info('Indeks pencarian sudah sesuai konfigurasi.');

            return self::SUCCESS;
        }

        try {
            $status = $index->sync(
                fn (int $done, int $total) => $this->line("Surah {$done}/{$total} diambil.")
            );
        } catch (Throwable $error) {
            $this->error($error->getMessage());

            report($error);

            return self::FAILURE;
        }

        if ($status['sync_status'] === 'complete') {
            $this->info("Indeks lengkap: {$status['synced_verses_count']} ayat.");
        } else {
            $this->warn(
                "Indeks PARSIAL: {$status['synced_chapters_count']} dari {$status['chapters_count']} surah, " .
                "{$status['synced_verses_count']} ayat."
            );
        }

        return self::SUCCESS;
    }
}
