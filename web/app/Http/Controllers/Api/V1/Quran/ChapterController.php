<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Throwable;

class ChapterController extends Controller
{
    /**
     * GET /quran/chapters?language=id
     *
     * Bahasa hanya memengaruhi translated_name (arti nama surah). Default-nya
     * Indonesia; name_arabic dan name_simple sama untuk semua bahasa.
     */
    public function index(
        Request $request,
        QuranFoundationService $quran
    ): JsonResponse {
        $language = $request->validate([
            'language' => ['sometimes', 'string', 'in:id,en,ar,ms'],
        ])['language'] ?? 'id';

        try {
            $data = Cache::remember(
                $quran->cacheKey("quran:chapters:v2:{$language}"),
                now()->addDays(7),
                fn () => $this->withCleanNames(
                    $quran->get('chapters', ['language' => $language])
                )
            );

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

    /**
     * Provider mengirim sebagian arti dengan backslash sisa escape,
     * misalnya "Hari Jum\'at".
     */
    private function withCleanNames(array $data): array
    {
        foreach ($data['chapters'] ?? [] as $index => $chapter) {
            if (is_string($chapter['translated_name']['name'] ?? null)) {
                $data['chapters'][$index]['translated_name']['name'] =
                    stripslashes($chapter['translated_name']['name']);
            }
        }

        return $data;
    }
}
