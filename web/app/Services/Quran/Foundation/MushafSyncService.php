<?php

namespace App\Services\Quran\Foundation;

use App\Models\QuranMushaf;
use App\Models\QuranMushafPage;
use App\Models\QuranSyncState;
use Illuminate\Support\Facades\DB;
use RuntimeException;
use Carbon\Carbon;

class MushafSyncService
{
    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    public function sync(int $mushafId = 1): array
    {
        // 1. Minta data Content Sync
        $response = $this->quran->get('resources/sync', [
            'bootstrap' => 'true',
            'resources' => "mushafs:{$mushafId}",
            'per_page' => 100,
        ]);

        // Struktur respons aktual:
        // response.sync.sync.mutations
        $syncData = $response['sync']['sync']
            ?? $response['sync']
            ?? [];

        if (($syncData['has_more'] ?? false) === true) {
            throw new RuntimeException(
                'Content Sync memiliki halaman lanjutan. Pagination perlu diproses sebelum bootstrap selesai.'
            );
        }

        $mutations = $syncData['mutations'] ?? [];

        // 2. Temukan URL Snapshot
        $snapshotUrl = null;

        foreach ($mutations as $mutation) {
            if (
                ($mutation['resource_group'] ?? null) === 'mushafs' &&
                (int) ($mutation['resource_id'] ?? 0) === $mushafId &&
                !empty($mutation['snapshot_url'])
            ) {
                $snapshotUrl = $mutation['snapshot_url'];
                break;
            }
        }

        if (!$snapshotUrl) {
            throw new RuntimeException(
                "Snapshot Mushaf {$mushafId} tidak ditemukan."
            );
        }

        // 3. Ambil Snapshot
        $snapshot = $this->quran->get($snapshotUrl);

        $records = $snapshot['records'] ?? [];

        if (!is_array($records) || empty($records)) {
            throw new RuntimeException(
                'Snapshot tidak memiliki records.'
            );
        }

        // 4. Pisahkan metadata Mushaf dan halaman
        $mushafRecord = null;
        $pageRecords = [];

        foreach ($records as $record) {
            $recordType = $record['record_type'] ?? null;

            if ($recordType === 'mushaf') {
                $mushafRecord = $record;
            }

            if ($recordType === 'mushaf_page') {
                $pageRecords[] = $record;
            }
        }

        if (!$mushafRecord) {
            throw new RuntimeException(
                'Metadata utama Mushaf tidak ditemukan.'
            );
        }

        $recordCounts = [];

        foreach ($records as $record) {
            $type = $record['record_type'] ?? 'unknown';

            $recordCounts[$type] = ($recordCounts[$type] ?? 0) + 1;
        }

        if (!$mushafRecord) {
            throw new RuntimeException(
                'Metadata utama Mushaf tidak ditemukan.'
            );
        }

        if (empty($pageRecords)) {
            throw new RuntimeException(
                'Record halaman tidak ditemukan. Distribusi: ' .
                    json_encode($recordCounts)
            );
        }

        $uniquePages = collect($pageRecords)
            ->pluck('page_number')
            ->unique()
            ->count();

        if ($uniquePages !== count($pageRecords)) {
            throw new RuntimeException(
                'Ditemukan nomor halaman duplikat.'
            );
        }

        $isComplete = count($pageRecords) >= (int) $mushafRecord['pages_count'];

        info('Quran Foundation Mushaf Snapshot Diagnostics', [
            'environment' => config('services.quran_foundation.environment'),
            'mushaf_name' => $mushafRecord['name'],
            'pages_expected' => (int) $mushafRecord['pages_count'],
            'page_records_received' => count($pageRecords),
            'unique_pages' => $uniquePages,
            'total_records' => count($records),
            'record_types' => $recordCounts,
            'first_page' => min(
                array_column($pageRecords, 'page_number')
            ),
            'last_page' => max(
                array_column($pageRecords, 'page_number')
            ),
        ]);

        // 5. Simpan seluruh data secara transaction-safe
        DB::transaction(function () use (
            $mushafRecord,
            $pageRecords,
            $mushafId,
            $snapshot,
            $syncData,
            $isComplete
        ) {
            $mushaf = QuranMushaf::updateOrCreate(
                [
                    'provider_mushaf_id' => $mushafId,
                ],
                [
                    'name' => $mushafRecord['name'],
                    'description' => $mushafRecord['description'] ?? null,
                    'pages_count' => $mushafRecord['pages_count'],
                    'lines_per_page' => $mushafRecord['lines_per_page'] ?? null,
                    'default_font_name' => $mushafRecord['default_font_name'] ?? null,
                    'mapping_mode' => $mushafRecord['mapping_mode'] ?? null,
                    'qirat_id' => $mushafRecord['qirat']['id'] ?? null,
                    'qirat_name' => $mushafRecord['qirat']['name'] ?? null,
                ]
            );

            $now = now();

            $rows = [];

            foreach ($pageRecords as $page) {
                $rows[] = [
                    'mushaf_id' => $mushaf->id,
                    'page_number' => $page['page_number'],
                    'first_verse_id' => $page['first_verse_id'] ?? null,
                    'last_verse_id' => $page['last_verse_id'] ?? null,
                    'first_word_id' => $page['first_word_id'] ?? null,
                    'last_word_id' => $page['last_word_id'] ?? null,
                    'verses_count' => $page['verses_count'] ?? 0,
                    'verse_mapping' => json_encode(
                        $page['verse_mapping'] ?? []
                    ),
                    'provider_updated_at' => !empty($page['updated_at'])
                        ? Carbon::parse($page['updated_at'])
                        ->utc()
                        ->format('Y-m-d H:i:s')
                        : null,
                    'created_at' => $now,
                    'updated_at' => $now,
                ];
            }

            foreach (array_chunk($rows, 200) as $chunk) {
                QuranMushafPage::upsert(
                    $chunk,
                    ['mushaf_id', 'page_number'],
                    [
                        'first_verse_id',
                        'last_verse_id',
                        'first_word_id',
                        'last_word_id',
                        'verses_count',
                        'verse_mapping',
                        'provider_updated_at',
                        'updated_at',
                    ]
                );
            }

            // Simpan state sinkronisasi hanya setelah data berhasil disimpan.
            // Pada data parsial, posisi sync tidak dimajukan supaya sinkronisasi
            // berikutnya tidak melewatkan halaman yang belum diterima.
            QuranSyncState::updateOrCreate(
                [
                    'provider' => 'quran_foundation',
                    'resource_key' => "mushafs:{$mushafId}",
                ],
                [
                    'sync_token' => $isComplete ? ($syncData['next_sync_token'] ?? null) : null,
                    'sync_sequence' => $isComplete ? ($syncData['sync_until_sequence'] ?? 0) : 0,
                    'schema_version' => $snapshot['schema_version'] ?? null,
                    'last_synced_at' => now(),
                ]
            );
        });

        return [
            'mushaf_id' => $mushafId,
            'name' => $mushafRecord['name'],
            'pages_expected' => (int) $mushafRecord['pages_count'],
            'pages_received' => count($pageRecords),
            'is_complete' => $isComplete,
            'sync_sequence' => $syncData['sync_until_sequence'] ?? null,
            'schema_version' => $snapshot['schema_version'] ?? null,
        ];
    }
}
