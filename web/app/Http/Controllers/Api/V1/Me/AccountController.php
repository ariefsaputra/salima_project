<?php

namespace App\Http\Controllers\Api\V1\Me;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AccountController extends Controller
{
    /**
     * DELETE /me
     *
     * Menghapus akun beserta semua datanya, untuk akun Google maupun tamu.
     * Semua perangkat yang memakai akun ini ikut keluar.
     */
    public function destroy(Request $request): JsonResponse
    {
        DB::transaction(function () use ($request): void {
            // Dikunci supaya tidak bersamaan dengan login atau sinkronisasi.
            $user = User::query()->lockForUpdate()->find($request->user()->id);

            // Token tidak punya foreign key. Bookmark, posisi baca, dan
            // progres mengaji terhapus lewat foreign key.
            $user?->tokens()->delete();
            $user?->delete();
        });

        return response()->json(['success' => true, 'data' => null]);
    }
}
