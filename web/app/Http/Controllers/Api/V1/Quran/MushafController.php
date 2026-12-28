<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Cache;
use RuntimeException;
use Throwable;

class MushafController extends Controller
{
    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    public function show(int $id): JsonResponse
    {
        if ($id !== 1) {
            return response()->json([
                'success' => false,
                'message' => 'Mushaf belum didukung.',
            ], 404);
        }

        try {
            $data = Cache::remember(
                $this->quran->cacheKey("salima.quran.mushafs.{$id}"),
                now()->addHours(24),
                function () use ($id) {

                    // 1. Request Content Sync
                    $syncResponse = $this->quran->get(
                        'resources/sync',
                        [
                            'bootstrap' => 'true',
                            'resources' => "mushafs:{$id}",
                            'per_page' => 100,
                        ]
                    );

                    // 2. Ambil struktur sync yang sebenarnya
                    $syncData = $syncResponse['sync']['sync']
                        ?? $syncResponse['sync']
                        ?? [];

                    $mutations = $syncData['mutations'] ?? [];

                    // 3. Cari snapshot Mushaf yang diminta
                    $snapshotUrl = null;

                    foreach ($mutations as $mutation) {
                        if (
                            ($mutation['resource_group'] ?? null) === 'mushafs' &&
                            (int) ($mutation['resource_id'] ?? 0) === $id &&
                            !empty($mutation['snapshot_url'])
                        ) {
                            $snapshotUrl = $mutation['snapshot_url'];
                            break;
                        }
                    }

                    if (!$snapshotUrl) {
                        throw new RuntimeException(
                            'Snapshot Mushaf tidak ditemukan pada mutations.'
                        );
                    }

                    // 4. Ambil snapshot menggunakan URL dari provider
                    $snapshot = $this->quran->get($snapshotUrl);

                    return [
                        'mushaf_id' => $id,
                        'sync' => [
                            'sync_until_sequence' =>
                            $syncData['sync_until_sequence'] ?? null,
                            'has_more' =>
                            $syncData['has_more'] ?? false,
                            'next_page_url' =>
                            $syncData['next_page_url'] ?? null,
                            'next_sync_token' =>
                            $syncData['next_sync_token'] ?? null,
                        ],
                        'snapshot' => $snapshot,
                    ];
                }
            );

            return response()->json([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => $data,
            ]);
        } catch (Throwable $error) {
            report($error);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil data Mushaf.',
                'debug' => app()->environment('local')
                    ? $error->getMessage()
                    : null,
            ], 502);
        }
    }
}
