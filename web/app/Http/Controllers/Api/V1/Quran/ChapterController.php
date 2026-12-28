<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Throwable;

class ChapterController extends Controller
{
    public function index(
        QuranFoundationService $quran
    ): JsonResponse {
        try {
            $data = $quran->get('chapters', [
                'language' => 'ar',
            ]);

            return response()->json([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => $data,
            ]);

        } catch (Throwable $error) {
            report($error);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil daftar surah.',
            ], 502);
        }
    }
}
