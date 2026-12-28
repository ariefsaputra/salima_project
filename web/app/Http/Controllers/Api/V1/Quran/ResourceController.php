<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Throwable;

class ResourceController extends Controller
{
    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    /**
     * Map ISO language code to Quran Foundation language_name.
     */
    private function languageMap(): array
    {
        return [
            'id' => 'indonesian',
            'en' => 'english',
            'ar' => 'arabic',
            'ms' => 'malay',
        ];
    }

    /**
     * Fetch resource and optionally filter by language locally.
     */
    private function fetch(
        string $resource,
        ?string $language = null
    ): JsonResponse {
        try {
            // Cache the complete catalog from provider.
            $data = Cache::remember(
                $this->quran->cacheKey("salima.quran.resources.{$resource}"),
                now()->addHours(24),
                fn () => $this->quran->get(
                    "resources/{$resource}"
                )
            );

            // Filter catalog locally.
            if ($language !== null) {
                $languageName = $this->languageMap()[$language];

                $items = $data[$resource] ?? [];

                $data[$resource] = array_values(
                    array_filter(
                        $items,
                        fn ($item) => strtolower(
                            $item['language_name'] ?? ''
                        ) === $languageName
                    )
                );
            }

            return response()->json([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => $data,
            ]);

        } catch (Throwable $error) {
            report($error);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil data resource Quran.',
            ], 502);
        }
    }

    public function translations(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'language' => [
                'sometimes',
                'string',
                'in:id,en,ar,ms',
            ],
        ]);

        return $this->fetch(
            'translations',
            $validated['language'] ?? null
        );
    }

    public function tafsirs(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'language' => [
                'sometimes',
                'string',
                'in:id,en,ar,ms',
            ],
        ]);

        return $this->fetch(
            'tafsirs',
            $validated['language'] ?? null
        );
    }

    public function recitations(): JsonResponse
    {
        return $this->fetch('recitations');
    }

    public function chapterReciters(): JsonResponse
    {
        return $this->fetch('chapter_reciters');
    }

    public function languages(): JsonResponse
    {
        return $this->fetch('languages');
    }
}
