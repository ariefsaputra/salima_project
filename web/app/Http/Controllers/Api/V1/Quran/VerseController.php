<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use App\Services\Quran\TafsirResponseFormatter;
use App\Services\Quran\TranslationRevisions;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Validator;
use Throwable;

class VerseController extends Controller
{
    public function __construct(
        private readonly QuranFoundationService $quranFoundationService,
        private readonly TafsirResponseFormatter $tafsirResponseFormatter,
        private readonly TranslationRevisions $revisions
    ) {}

    /**
     * Parameter Word by Word dan Mushaf QCF V2.
     */
    private function wordParams(): array
    {
        return [
            'words' => 'true',
            'mushaf' => 1,
            'word_fields' => implode(',', [
                'code_v2',
                'text_qpc_hafs',
                'page_number',
                'line_number',
                'v2_page',
                'position',
                'audio_url',
                'char_type_name',
            ]),
        ];
    }

    /**
     * Parameter terjemahan.
     *
     * Contoh:
     * translations=33
     * translations=33,85
     */
    private function translationParams(Request $request): array
    {
        $translations = $request->query('translations');

        if ($translations === null || $translations === '') {
            return [];
        }

        Validator::make(
            ['translations' => $translations],
            [
                'translations' => [
                    'string',
                    'regex:/^[1-9][0-9]*(,[1-9][0-9]*)*$/',
                ],
            ]
        )->validate();

        $ids = array_values(array_unique(
            array_map('intval', explode(',', $translations))
        ));

        return [
            'translations' => implode(',', $ids),
        ];
    }

    /**
     * Parameter tafsir.
     *
     * Contoh:
     * tafsirs=926
     * tafsirs=926,169
     */
    private function tafsirParams(Request $request): array
    {
        $tafsirs = $request->query('tafsirs');

        if ($tafsirs === null || $tafsirs === '') {
            return [];
        }

        Validator::make(
            ['tafsirs' => $tafsirs],
            [
                'tafsirs' => [
                    'string',
                    'regex:/^[1-9][0-9]*(,[1-9][0-9]*)*$/',
                ],
            ]
        )->validate();

        $ids = array_values(array_unique(
            array_map('intval', explode(',', $tafsirs))
        ));

        return [
            'tafsirs' => implode(',', $ids),
        ];
    }

    /**
     * Parameter pagination.
     */
    private function paginationParams(Request $request): array
    {
        $validated = $request->validate([
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        return [
            'page' => (int) ($validated['page'] ?? 1),
            'per_page' => (int) ($validated['per_page'] ?? 20),
        ];
    }

    /**
     * Membuat cache key berdasarkan parameter request.
     */
    private function cacheKey(string $type, array $params): string
    {
        ksort($params);

        return $this->quranFoundationService->cacheKey(
            'quran:verses:v3:' . $type . ':' . md5(json_encode($params))
        );
    }

    /**
     * Jalankan pengambilan data dan ubah kegagalan provider
     * menjadi respons error yang konsisten.
     */
    private function respond(callable $fetch): JsonResponse
    {
        try {
            // Setelah cache, supaya perubahan revisi langsung berlaku.
            $data = $this->revisions->addTo($fetch());
        } catch (Throwable $error) {
            // Provider menjawab 404: ayat memang tidak ada.
            if ($error->getCode() === 404) {
                return response()->json([
                    'success' => false,
                    'message' => 'Ayat tidak ditemukan.',
                ], 404);
            }

            report($error);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil data ayat.',
            ], 502);
        }

        return response()->json([
            'success' => true,
            'provider' => 'quran_foundation',
            'data' => $data,
        ]);
    }

    /**
     * GET /quran/verses/by-chapter/{chapter}
     */
    public function byChapter(
        Request $request,
        int $chapter
    ): JsonResponse {
        if ($chapter < 1 || $chapter > 114) {
            return response()->json([
                'success' => false,
                'message' => 'Nomor surah harus antara 1 sampai 114.',
            ], 422);
        }

        $params = array_merge(
            $this->wordParams(),
            $this->paginationParams($request),
            $this->translationParams($request),
            $this->tafsirParams($request)
        );

        $cacheKey = $this->cacheKey(
            "chapter:{$chapter}",
            $params
        );

        return $this->respond(fn () => Cache::remember(
            $cacheKey,
            now()->addDays(7),
            function () use ($chapter, $params) {
                $response = $this->quranFoundationService->get(
                    "verses/by_chapter/{$chapter}",
                    $params
                );

                if (
                    isset($params['tafsirs']) &&
                    isset($response['verses']) &&
                    is_array($response['verses'])
                ) {
                    $response['verses'] = $this->tafsirResponseFormatter
                        ->formatVerses($response['verses']);
                }

                return $response;
            }
        ));
    }

    /**
     * GET /quran/verses/by-key/{verseKey}
     */
    public function byKey(
        Request $request,
        string $verseKey
    ): JsonResponse {
        if (!preg_match(
            '/^([1-9][0-9]{0,2}):([1-9][0-9]{0,2})$/',
            $verseKey,
            $matches
        )) {
            return response()->json([
                'success' => false,
                'message' => 'Format verse key tidak valid. Contoh: 2:255.',
            ], 422);
        }

        $chapter = (int) $matches[1];

        if ($chapter > 114) {
            return response()->json([
                'success' => false,
                'message' => 'Nomor surah tidak valid.',
            ], 422);
        }

        $params = array_merge(
            $this->wordParams(),
            $this->translationParams($request),
            $this->tafsirParams($request)
        );

        $cacheKey = $this->cacheKey(
            "key:{$verseKey}",
            $params
        );

        return $this->respond(fn () => Cache::remember(
            $cacheKey,
            now()->addDays(30),
            function () use ($verseKey, $params) {
                $response = $this->quranFoundationService->get(
                    "verses/by_key/{$verseKey}",
                    $params
                );

                if (
                    isset($params['tafsirs']) &&
                    isset($response['verse']) &&
                    is_array($response['verse'])
                ) {
                    $response['verse'] = $this->tafsirResponseFormatter
                        ->formatVerse($response['verse']);
                }

                return $response;
            }
        ));
    }

    /**
     * GET /quran/verses/by-page/{page}
     */
    public function byPage(
        Request $request,
        int $page
    ): JsonResponse {
        if ($page < 1 || $page > 604) {
            return response()->json([
                'success' => false,
                'message' => 'Nomor halaman harus antara 1 sampai 604.',
            ], 422);
        }

        $params = array_merge(
            $this->wordParams(),
            $this->translationParams($request),
            $this->tafsirParams($request)
        );

        $cacheKey = $this->cacheKey(
            "page:{$page}",
            $params
        );

        return $this->respond(fn () => Cache::remember(
            $cacheKey,
            now()->addDays(30),
            function () use ($page, $params) {
                $response = $this->quranFoundationService->getAllVerses(
                    "verses/by_page/{$page}",
                    $params
                );

                if (
                    isset($params['tafsirs']) &&
                    isset($response['verses']) &&
                    is_array($response['verses'])
                ) {
                    $response['verses'] = $this->tafsirResponseFormatter
                        ->formatVerses($response['verses']);
                }

                return $response;
            }
        ));
    }
}
