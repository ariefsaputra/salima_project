<?php

namespace App\Services\Auth;

use App\Exceptions\InvalidGoogleTokenException;
use Firebase\JWT\JWK;
use Firebase\JWT\JWT;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Throwable;

/**
 * Memeriksa ID token Google sesuai
 * https://developers.google.com/identity/gsi/web/guides/verify-google-id-token
 */
class GoogleTokenVerifier
{
    private const KEYS_URL = 'https://www.googleapis.com/oauth2/v3/certs';

    private const CACHE_KEY = 'google_id_token_keys';

    private const ISSUERS = ['accounts.google.com', 'https://accounts.google.com'];

    /** Toleransi selisih jam antara server ini dan Google, dalam detik. */
    private const LEEWAY = 60;

    /**
     * @throws InvalidGoogleTokenException
     */
    public function verify(string $idToken, string $clientId): GoogleIdentity
    {
        // Di luar try: kunci yang gagal diambil bukan kesalahan pengguna.
        $keys = JWK::parseKeySet($this->keys(), 'RS256');

        try {
            JWT::$leeway = self::LEEWAY;
            $claims = (array) JWT::decode($idToken, $keys);
        } catch (Throwable $error) {
            throw new InvalidGoogleTokenException('Token Google ditolak.', previous: $error);
        }

        $id = $claims['sub'] ?? null;

        // JWT::decode hanya memeriksa exp jika klaimnya ada.
        if (! isset($claims['exp'])
            || ($claims['aud'] ?? null) !== $clientId
            || ! in_array($claims['iss'] ?? null, self::ISSUERS, true)
            || ! is_string($id) || $id === '' || strlen($id) > 255) {
            throw new InvalidGoogleTokenException('Klaim token Google tidak sesuai.');
        }

        $email = ($claims['email_verified'] ?? false) === true ? $claims['email'] ?? null : null;

        return new GoogleIdentity(
            id: $id,
            name: Str::limit(trim($claims['name'] ?? '') ?: 'Pengguna Salima', 255, ''),
            email: $email,
        );
    }

    /**
     * Google mengganti kuncinya berkala dan mengumumkan yang baru lebih awal,
     * jadi cukup disimpan selama masa berlaku yang disebutkan responsnya.
     *
     * @return array<string, mixed>
     */
    private function keys(): array
    {
        $cached = Cache::get(self::CACHE_KEY);

        if (is_array($cached)) {
            return $cached;
        }

        $response = Http::acceptJson()->timeout(10)->get(self::KEYS_URL)->throw();
        $keys = $response->json();
        $maxAge = Str::match('/max-age=(\d+)/', $response->header('Cache-Control'));

        // Diperiksa sebelum disimpan, supaya jawaban rusak tidak tertahan di cache.
        JWK::parseKeySet((array) $keys, 'RS256');
        Cache::put(self::CACHE_KEY, $keys, min((int) $maxAge ?: 3600, 86400));

        return $keys;
    }
}
