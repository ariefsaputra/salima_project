<?php

namespace App\Services\Quran\Foundation;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use RuntimeException;

class QuranFoundationTokenService
{
    private const CACHE_KEY = 'qf_content_access_token';

    public function getAccessToken(): string
    {
        $clientId = config('services.quran_foundation.client_id');
        $clientSecret = config('services.quran_foundation.client_secret');
        $authBaseUrl = config('services.quran_foundation.auth_base_url');

        if (!$clientId || !$clientSecret) {
            throw new RuntimeException(
                'Quran Foundation credentials belum dikonfigurasi.'
            );
        }

        return Cache::remember(
            $this->cacheKey(),
            now()->addMinutes(55),
            function () use ($clientId, $clientSecret, $authBaseUrl) {
                $response = Http::asForm()
                    ->withBasicAuth($clientId, $clientSecret)
                    ->acceptJson()
                    ->timeout(30)
                    ->post($authBaseUrl . '/oauth2/token', [
                        'grant_type' => 'client_credentials',
                        'scope' => 'content',
                    ]);

                if ($response->failed()) {
                    throw new RuntimeException(
                        'Gagal memperoleh token Quran Foundation. HTTP ' .
                        $response->status()
                    );
                }

                $accessToken = $response->json('access_token');

                if (!is_string($accessToken) || $accessToken === '') {
                    throw new RuntimeException(
                        'Access token tidak ditemukan pada respons Quran Foundation.'
                    );
                }

                $expiresIn = (int) $response->json('expires_in', 3600);

                // Cache akan otomatis kedaluwarsa sebelum token habis.
                Cache::put(
                    $this->cacheKey(),
                    $accessToken,
                    now()->addSeconds(max(60, $expiresIn - 120))
                );

                return $accessToken;
            }
        );
    }

    /**
     * Token PRELIVE dan PRODUCTION tidak boleh tertukar.
     */
    private function cacheKey(): string
    {
        return self::CACHE_KEY . ':' . config('services.quran_foundation.environment');
    }

    public function clearToken(): void
    {
        Cache::forget($this->cacheKey());
    }
}
