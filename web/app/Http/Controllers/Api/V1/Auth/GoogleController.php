<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Exceptions\InvalidGoogleTokenException;
use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\Auth\GoogleSignInService;
use App\Services\Auth\GoogleTokenVerifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Laravel\Sanctum\PersonalAccessToken;
use Throwable;

class GoogleController extends Controller
{
    public function __construct(
        private readonly GoogleTokenVerifier $verifier,
        private readonly GoogleSignInService $accounts,
    ) {}

    /**
     * GET /auth/google
     *
     * Client ID untuk membuka pilihan akun Google di aplikasi.
     */
    public function show(): JsonResponse
    {
        $clientId = config('services.google.client_id');

        return $clientId
            ? response()->json(['success' => true, 'data' => ['client_id' => $clientId]])
            : $this->notConfigured();
    }

    /**
     * POST /auth/google
     *
     * Token tamu boleh disertakan supaya datanya ikut pindah. Token itu tidak
     * berlaku lagi setelah login berhasil.
     */
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['id_token' => ['required', 'string', 'max:8192']]);
        $clientId = config('services.google.client_id');

        if (! $clientId) {
            return $this->notConfigured();
        }

        try {
            $identity = $this->verifier->verify($data['id_token'], $clientId);
        } catch (InvalidGoogleTokenException $error) {
            // Dicatat karena penyebab yang umum adalah client ID yang salah.
            report($error);

            return $this->error('Login Google ditolak. Coba masuk lagi.', 422);
        } catch (Throwable $error) {
            report($error);

            return $this->error('Google tidak dapat dihubungi. Coba lagi nanti.', 502);
        }

        $previous = PersonalAccessToken::findToken($request->bearerToken() ?? '');
        $owner = $previous?->tokenable;
        $user = $this->accounts->signIn($identity, $owner instanceof User ? $owner : null);

        if ($previous?->tokenable_id === $user->id) {
            $previous->delete();
        }

        return response()->json([
            'success' => true,
            'data' => [
                'token' => $user->createToken('google')->plainTextToken,
                'token_type' => 'Bearer',
                'user' => [
                    'id' => $user->id,
                    'is_guest' => $user->isGuest(),
                    'name' => $user->name,
                    'email' => $user->email,
                ],
            ],
        ]);
    }

    private function notConfigured(): JsonResponse
    {
        return $this->error('Login Google belum tersedia di server ini.', 503);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $status);
    }
}
