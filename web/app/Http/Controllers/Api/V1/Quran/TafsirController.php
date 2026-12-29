<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Exceptions\TafsirNotFoundException;
use App\Http\Controllers\Controller;
use App\Services\Quran\TafsirService;
use App\Services\Quran\VerseKey;
use Illuminate\Http\JsonResponse;
use Throwable;

class TafsirController extends Controller
{
    public function __construct(
        private readonly TafsirService $tafsir
    ) {}

    /**
     * GET /quran/tafsirs
     */
    public function index(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => ['tafsirs' => $this->tafsir->kitabs()],
        ]);
    }

    /**
     * GET /quran/tafsirs/{id}/verses/{verseKey}
     */
    public function show(string $id, string $verseKey): JsonResponse
    {
        $verse = VerseKey::tryParse($verseKey);

        if ($verse === null) {
            return $this->error('Ayat tidak valid. Contoh: 2:255.', 422);
        }

        try {
            $data = $this->tafsir->verse($id, $verse);
        } catch (TafsirNotFoundException $error) {
            return $this->error($error->getMessage(), 404);
        } catch (Throwable $error) {
            report($error);

            return $this->error('Gagal mengambil tafsir.', 502);
        }

        return response()->json(['success' => true, 'data' => $data]);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json(['success' => false, 'message' => $message], $status);
    }
}
