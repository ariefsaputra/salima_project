<?php

namespace App\Http\Controllers\Api\V1\Auth;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

class GuestController extends Controller
{
    /**
     * POST /auth/guest
     *
     * Token hanya dikirim sekali. Aplikasi menyimpannya di penyimpanan aman HP.
     */
    public function store(): JsonResponse
    {
        [$user, $token] = DB::transaction(function (): array {
            $user = User::create(['name' => 'Tamu']);

            return [$user, $user->createToken('guest')->plainTextToken];
        });

        return response()->json([
            'success' => true,
            'data' => [
                'token' => $token,
                'token_type' => 'Bearer',
                'user' => [
                    'id' => $user->id,
                    'is_guest' => $user->isGuest(),
                ],
            ],
        ], 201);
    }
}
