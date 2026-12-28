<?php

namespace App\Services\Quran\Foundation;

use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class QuranFoundationService
{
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
                    $response->status()
            );
        }

        return $response->json() ?? [];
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
        ])
            ->acceptJson()
            ->timeout(60)
            ->get(
                rtrim($baseUrl, '/') . $path,
                $params
            );
    }
}
