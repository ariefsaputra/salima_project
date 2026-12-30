<?php

namespace App\Services\Quran\Foundation;

use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class QuranFoundationService
{
    private const MAX_PER_PAGE = 50;

    public function __construct(
        private readonly QuranFoundationTokenService $tokenService
    ) {}

    public function get(string $endpoint, array $params = []): array
    {
        $baseUrl = config('services.quran_foundation.api_base_url');
        $clientId = config('services.quran_foundation.client_id');

        if (!$clientId) {
            throw new RuntimeException(
                'Quran Foundation client ID belum dikonfigurasi.'
            );
        }

        $response = $this->sendRequest(
            $baseUrl,
            $endpoint,
            $clientId,
            $params
        );

        // Jika token kedaluwarsa, minta token baru dan ulangi sekali.
        if ($response->status() === 401) {
            $this->tokenService->clearToken();

            $response = $this->sendRequest(
                $baseUrl,
                $endpoint,
                $clientId,
                $params
            );
        }

        if ($response->failed()) {
            throw new RuntimeException(
                'Quran Foundation API gagal. HTTP ' .
                    $response->status(),
                $response->status()
            );
        }

        return $response->json() ?? [];
    }

    /**
     * Ambil seluruh ayat dari endpoint verses yang berpaginasi.
     *
     * Default provider hanya 10 ayat per request (maksimum 50), sehingga
     * satu halaman mushaf bisa terpotong tanpa per_page dan next_page.
     */
    public function getAllVerses(string $endpoint, array $params = []): array
    {
        $result = [];
        $verses = [];
        $page = 1;

        do {
            $response = $this->get($endpoint, array_merge($params, [
                'page' => $page,
                'per_page' => self::MAX_PER_PAGE,
            ]));

            if ($result === []) {
                $result = $response;
            }

            $verses = array_merge($verses, $response['verses'] ?? []);

            $nextPage = (int) ($response['pagination']['next_page'] ?? 0);
            $hasMore = $nextPage > $page;
            $page = $nextPage;
        } while ($hasMore);

        if (isset($result['verses'])) {
            $result['verses'] = $verses;
        }

        // Seluruh ayat sudah digabung, jadi tidak ada halaman berikutnya.
        if (isset($result['pagination'])) {
            $result['pagination'] = array_merge($result['pagination'], [
                'per_page' => max(self::MAX_PER_PAGE, count($verses)),
                'current_page' => 1,
                'next_page' => null,
                'total_pages' => 1,
                'total_records' => count($verses),
            ]);
        }

        return $result;
    }

    /**
     * Cache key per environment provider, agar data PRELIVE
     * tidak pernah tersaji setelah pindah ke PRODUCTION.
     */
    public function cacheKey(string $key): string
    {
        return 'qf:' . config('services.quran_foundation.environment') . ':' . $key;
    }

    private function sendRequest(
        string $baseUrl,
        string $endpoint,
        string $clientId,
        array $params
    ): Response {
        $endpoint = ltrim($endpoint, '/');

        // Snapshot URL dari Content Sync:
        // /api/v4/resources/snapshots/...
        if (str_starts_with($endpoint, 'api/v4/')) {
            $path = '/content/' . $endpoint;
        } else {
            // Endpoint Content API biasa:
            // chapters, verses/by_page/1, resources/sync
            $path = '/content/api/v4/' . $endpoint;
        }

        return Http::withHeaders([
            'x-auth-token' => $this->tokenService->getAccessToken(),
            'x-client-id' => $clientId,
            // Tanpa ini Guzzle tidak meminta kompresi, padahal JSON-nya besar.
            'Accept-Encoding' => 'gzip',
        ])
            ->acceptJson()
            // Perintah sinkronisasi mengunduh snapshot besar; di hosting yang
            // koneksinya lambat, 60 detik tidak cukup.
            ->timeout(app()->runningInConsole() ? 600 : 60)
            ->get(
                rtrim($baseUrl, '/') . $path,
                $params
            );
    }
}
