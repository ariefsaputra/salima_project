<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Validation\ValidationException;
use Throwable;

class NavigationController extends Controller
{
    private array $navigationTypes = [
        'juzs' => [
            'label' => 'Juz',
            'singular' => 'juz',
            'max' => 30,
            'endpoint' => 'verses/by_juz',
        ],
        'hizbs' => [
            'label' => 'Hizb',
            'singular' => 'hizb',
            'max' => 60,
            'endpoint' => 'verses/by_hizb',
        ],
        'rub-el-hizbs' => [
            'label' => 'Rub el Hizb',
            'singular' => 'rub',
            'max' => 240,
            'endpoint' => 'verses/by_rub',
        ],
        'manzils' => [
            'label' => 'Manzil',
            'singular' => 'manzil',
            'max' => 7,
            'endpoint' => 'verses/by_manzil',
        ],
        'rukus' => [
            'label' => 'Ruku',
            'singular' => 'ruku',
            'max' => 558,
            'endpoint' => 'verses/by_ruku',
        ],
    ];

    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    /**
     * GET /api/v1/quran/navigation
     */
    public function index(): JsonResponse
    {
        $data = [];

        foreach ($this->navigationTypes as $key => $config) {
            $data[$key] = [
                'type' => $key,
                'label' => $config['label'],
                'total' => $config['max'],
                'items' => $this->buildItems(
                    $config['label'],
                    $config['max']
                ),
            ];
        }

        return response()->json([
            'success' => true,
            'data' => $data,
        ]);
    }

    /**
     * GET /api/v1/quran/navigation/{type}
     */
    public function list(string $type): JsonResponse
    {
        $config = $this->getTypeConfig($type);

        if (!$config) {
            return $this->notFound('Jenis navigasi tidak ditemukan.');
        }

        return response()->json([
            'success' => true,
            'data' => [
                'type' => $type,
                'label' => $config['label'],
                'total' => $config['max'],
                'items' => $this->buildItems(
                    $config['label'],
                    $config['max']
                ),
            ],
        ]);
    }

    /**
     * GET /api/v1/quran/navigation/{type}/{number}/verses
     */
    public function verses(
        Request $request,
        string $type,
        int $number
    ): JsonResponse {
        $config = $this->getTypeConfig($type);

        if (!$config) {
            return $this->notFound('Jenis navigasi tidak ditemukan.');
        }

        if ($number < 1 || $number > $config['max']) {
            return response()->json([
                'success' => false,
                'message' => "Nomor {$config['label']} tidak valid.",
                'errors' => [
                    'number' => [
                        "Nomor harus antara 1 sampai {$config['max']}."
                    ],
                ],
            ], 422);
        }

        $validated = $request->validate([
            'page' => ['sometimes', 'integer', 'min:1'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
            'words' => ['sometimes', 'boolean'],
            'language' => ['sometimes', 'string', 'max:10'],
        ]);

        $params = [
            'page' => $validated['page'] ?? 1,
            'per_page' => $validated['per_page'] ?? 50,
            'words' => $validated['words'] ?? false,
            'language' => $validated['language'] ?? 'en',
            'fields' => implode(',', [
                'chapter_id',
                'verse_number',
                'verse_key',
                'juz_number',
                'hizb_number',
                'rub_el_hizb_number',
                'page_number',
                'ruku_number',
                'manzil_number',
            ]),
        ];

        if ($params['words']) {
            $params['word_fields'] = implode(',', [
                'code_v2',
                'text_qpc_hafs',
                'page_number',
                'line_number',
                'v2_page',
                'position',
                'audio_url',
                'char_type_name',
            ]);
        }

        $cacheKey = $this->quran->cacheKey('quran:navigation:' . md5(json_encode([
            'type' => $type,
            'number' => $number,
            'params' => $params,
        ])));

        try {
            $result = Cache::remember(
                $cacheKey,
                now()->addMinutes(15),
                fn() => $this->quran->get(
                    $config['endpoint'] . '/' . $number,
                    $params
                )
            );

            return response()->json([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => $result,
                'meta' => [
                    'navigation_type' => $type,
                    'navigation_number' => $number,
                    'page' => $params['page'],
                    'per_page' => $params['per_page'],
                    'words_included' => $params['words'],
                ],
            ]);
        } catch (Throwable $e) {
            report($e);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil data navigasi Al-Quran.',
            ], 502);
        }
    }

    private function getTypeConfig(string $type): ?array
    {
        return $this->navigationTypes[$type] ?? null;
    }

    private function buildItems(string $label, int $total): array
    {
        $items = [];

        for ($number = 1; $number <= $total; $number++) {
            $items[] = [
                'number' => $number,
                'name' => "{$label} {$number}",
            ];
        }

        return $items;
    }

    private function notFound(string $message): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => $message,
        ], 404);
    }
}
