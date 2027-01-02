<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\VerseKey;
use App\Services\Quran\Words\RelatedWordService;
use App\Services\Quran\Words\WordService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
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

    /**
     * GET /quran/verses/by-chapter/{chapter}/words
     */
    public function chapter(Request $request, int $chapter, WordService $words): JsonResponse
    {
        if ($chapter < 1 || $chapter > 114) {
            return $this->error('Nomor surah harus antara 1 sampai 114.', 422);
        }

        $validated = $request->validate([
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        try {
            $data = $words->chapter(
                $chapter,
                (int) ($validated['page'] ?? 1),
                (int) ($validated['per_page'] ?? 20)
            );
        } catch (Throwable $error) {
            if ($error->getCode() === 404) {
                return $this->error('Surah tidak ditemukan.', 404);
            }

            report($error);

            return $this->error('Gagal mengambil arti per kata.', 502);
        }

        return response()->json(['success' => true, 'data' => $data]);
    }

    /**
     * GET /quran/verses/{verseKey}/words/{position}/related
     */
    public function related(
        Request $request,
        string $verseKey,
        int $position,
        RelatedWordService $words
    ): JsonResponse {
        $verse = VerseKey::tryParse($verseKey);

        if ($verse === null) {
            return $this->error('Ayat tidak valid. Contoh: 2:255.', 422);
        }

        $validated = $request->validate([
            // root: kata seakar. form: kata yang bentuknya juga sama.
            'match' => ['sometimes', 'in:root,form'],
            'page' => ['sometimes', 'integer', 'min:1', 'max:10000'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $data = $words->find(
            $verse,
            $position,
            $validated['match'] ?? 'root',
            (int) ($validated['page'] ?? 1),
            (int) ($validated['per_page'] ?? 50)
        );

        return $data === null
            ? $this->error('Kata ini tidak punya akar kata.', 404)
            : response()->json(['success' => true, 'data' => $data]);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $status);
    }
}
