<?php

namespace App\Console\Commands;

use App\Services\Quran\Words\WordImporter;
use Illuminate\Console\Command;
use Throwable;

class ImportQuranWords extends Command
{
    protected $signature = 'quran:words-import
        {--if-missing : Only when the word table is not complete}';

    protected $description = 'Import word composition and roots from the Quranic Arabic Corpus';

    public function handle(WordImporter $importer): int
    {
        if ($this->option('if-missing') && $importer->isComplete()) {
            $this->info('Susunan kata sudah lengkap.');

            return self::SUCCESS;
        }

        try {
            $this->info("Susunan {$importer->import()} kata tersimpan.");
        } catch (Throwable $error) {
            $this->error($error->getMessage());

            report($error);

            return self::FAILURE;
        }

        return self::SUCCESS;
    }
}
