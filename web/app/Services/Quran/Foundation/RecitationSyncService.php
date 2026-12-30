<?php

namespace App\Services\Quran\Foundation;

use Illuminate\Support\Facades\Cache;
use RuntimeException;

/**
 * Daftar berkas audio per ayat dari Content Sync, untuk unduhan di HP.
 *
 * Ketentuan Quran Foundation 3.1 mengizinkan unduhan murottal tanpa batas waktu
 * hanya jika daftarnya diperoleh dan diperbarui lewat Content Sync, paling lama
 * setiap 7 hari. Karena itu daftar ini tidak boleh diambil dari endpoint
 * recitations biasa.
 *
 * @see https://api-docs.quran.foundation/legal/developer-terms/
 */
class RecitationSyncService
{
    private const CACHE_HOURS = 24;

    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    /**
     * URL asli provider per verse key. Kosong jika murottal ini tidak (lagi)
     * dipublikasikan di Content Sync.
     *
     * @return array<string, string>
     */
    public function files(int $recitationId): array
    {
        return Cache::remember(
            $this->quran->cacheKey("quran:recitation-sync:v1:{$recitationId}"),
            now()->addHours(self::CACHE_HOURS),
            fn () => $this->fetch($recitationId)
        );
    }

    private function fetch(int $recitationId): array
    {
        $response = $this->quran->get('resources/sync', [
            'bootstrap' => 'true',
            'resources' => "recitations:{$recitationId}",
            'per_page' => 100,
        ]);
        $sync = $response['sync']['sync'] ?? $response['sync'] ?? [];

        // Bentuk yang tidak dikenali tidak boleh terbaca sebagai "sudah dihapus",
        // karena HP akan menghapus unduhannya.
        if (!is_array($sync['mutations'] ?? null) || ($sync['has_more'] ?? false)) {
            throw new RuntimeException('Respons Content Sync murottal tidak dikenali.');
        }

        foreach ($sync['mutations'] as $mutation) {
            if (
                ($mutation['resource_group'] ?? null) === 'recitations'
                && (int) ($mutation['resource_id'] ?? 0) === $recitationId
                && !empty($mutation['snapshot_url'])
            ) {
                return $this->snapshot($mutation['snapshot_url']);
            }
        }

        return [];
    }

    private function snapshot(string $url): array
    {
        $records = $this->quran->get($url)['records'] ?? null;

        if (!is_array($records)) {
            throw new RuntimeException('Snapshot murottal tidak memiliki records.');
        }

        $files = [];

        foreach ($records as $record) {
            if (
                ($record['record_type'] ?? null) === 'audio_file'
                && !empty($record['verse_key'])
                && !empty($record['url'])
            ) {
                $files[$record['verse_key']] = $record['url'];
            }
        }

        return $files;
    }
}
