<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LogoutController extends Controller
{
    /**
     * POST /auth/logout
     *
     * Hanya token perangkat ini yang dicabut. Data akun tetap tersimpan.
     */
    public function __invoke(Request $request): JsonResponse
    {
        $user = $request->user();

        // Akun tamu tidak punya jalan masuk lain, jadi datanya akan hilang.
        if ($user->isGuest()) {
            return response()->json([
                'success' => false,
                'message' => 'Akun tamu tidak dapat keluar.',
            ], 422);
        }

        $user->currentAccessToken()->delete();

        return response()->json(['success' => true, 'data' => null]);
    }
}
