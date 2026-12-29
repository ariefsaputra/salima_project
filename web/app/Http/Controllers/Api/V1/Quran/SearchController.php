<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Search\QuranSearchService;
use App\Services\Quran\Search\SearchIndexService;
use App\Services\Quran\Search\SearchTextNormalizer;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SearchController extends Controller
{
    public function __construct(
        private readonly QuranSearchService $search,
        private readonly SearchIndexService $index,
        private readonly SearchTextNormalizer $normalizer
    ) {}

    /**
     * GET /quran/search?q=
     */
    public function index(Request $request): JsonResponse
    {
        $params = $request->validate([
            // Cukup untuk menempel satu ayat berharakat yang panjang.
            'q' => ['required', 'string', 'max:500'],
            'translation' => ['sometimes', 'integer', 'min:1'],
            'chapter' => ['sometimes', 'integer', 'between:1,114'],
            'page' => ['sometimes', 'integer', 'min:1', 'max:10000'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        if (mb_strlen($this->normalizer->normalize($params['q'])) < 2) {
            return $this->error('Kata kunci minimal 2 huruf atau angka.', 422);
        }

        $status = $this->index->status();

        if ($status['sync_status'] === 'empty') {
            return $this->error('Indeks pencarian belum tersedia.', 503);
        }

        $translation = (int) ($params['translation']
            ?? config('services.quran_foundation.search_translations')[0]);

        if (! $this->search->hasTranslation($translation)) {
            return $this->error('Terjemahan tidak tersedia untuk pencarian.', 422);
        }

        return response()->json([
            'success' => true,
            'provider' => 'quran_foundation',
            'data' => [
                ...$this->search->search(
                    $params['q'],
                    $translation,
                    isset($params['chapter']) ? (int) $params['chapter'] : null,
                    (int) ($params['page'] ?? 1),
                    (int) ($params['per_page'] ?? 20)
                ),
                'index' => $status,
            ],
        ]);
    }

    private function error(string $message, int $status): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => $message,
        ], $status);
    }
}
