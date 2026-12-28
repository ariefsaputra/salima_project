<?php

namespace App\Console\Commands;

use App\Services\Quran\Foundation\MushafSyncService;
use Illuminate\Console\Command;
use Throwable;

class SyncQuranMushaf extends Command
{
    protected $signature = 'quran:mushaf-sync {id=1}';

    protected $description = 'Synchronize Quran Foundation Mushaf metadata';

    public function handle(MushafSyncService $service): int
    {
        $id = (int) $this->argument('id');

        try {
            $this->info("Memulai sinkronisasi Mushaf {$id}...");

            $result = $service->sync($id);

            $this->newLine();

            if ($result['is_complete']) {
                $this->info('Sinkronisasi lengkap.');
            } else {
                $this->warn(
                    "Sinkronisasi PARSIAL: {$result['pages_received']} dari " .
                    "{$result['pages_expected']} halaman diterima."
                );
            }

            $this->table(
                ['Informasi', 'Nilai'],
                [
                    ['Mushaf ID', $result['mushaf_id']],
                    ['Nama', $result['name']],
                    ['Halaman diharapkan', $result['pages_expected']],
                    ['Halaman diterima', $result['pages_received']],
                    ['Sync sequence', $result['sync_sequence']],
                    ['Schema version', $result['schema_version']],
                ]
            );

            return self::SUCCESS;

        } catch (Throwable $error) {
            $this->error($error->getMessage());

            report($error);

            return self::FAILURE;
        }
    }
}