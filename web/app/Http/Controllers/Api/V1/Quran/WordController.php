<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\VerseKey;
use App\Services\Quran\Words\WordService;
use Illuminate\Http\JsonResponse;
use Throwable;

class WordController extends Controller
{
    /**
     * GET /quran/verses/{verseKey}/words
     */
    public function index(string $verseKey, WordService $words): JsonResponse
    {
        $verse = VerseKey::tryParse($verseKey);

        if ($verse === null) {
            return $this->error('Ayat tidak valid. Contoh: 2:255.', 422);
        }

        try {
            $data = $words->verse($verse);
        } catch (Throwable $error) {
            if ($error->getCode() === 404) {
                return $this->error('Ayat tidak ditemukan.', 404);
            }

            report($error);

            return $this->error('Gagal mengambil susunan kata.', 502);
        }

        return response()->json(['success' => true, 'data' => $data]);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $status);
    }
}
