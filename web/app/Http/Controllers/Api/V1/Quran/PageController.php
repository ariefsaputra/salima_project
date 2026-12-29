<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Services\Quran\Foundation\QuranFoundationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Cache;
use Throwable;

class PageController extends Controller
{
    public function show(
        int $page,
        QuranFoundationService $quran
    ): JsonResponse {
        if ($page < 1 || $page > 604) {
            return response()->json([
                'success' => false,
                'message' => 'Nomor halaman harus antara 1 sampai 604.',
            ], 422);
        }

        try {
            $data = Cache::remember(
                $quran->cacheKey("quran:pages:{$page}"),
                now()->addDays(30),
                fn () => $quran->getAllVerses(
                    "verses/by_page/{$page}",
                    [
                        'mushaf' => 1,
                        'words' => true,
                        'word_fields' => implode(',', [
                            'code_v2',
                            'text_qpc_hafs',
                            'page_number',
                            'line_number',
                            'v2_page',
                        ]),
                    ]
                )
            );

            return response()->json([
                'success' => true,
                'provider' => 'quran_foundation',
                'mushaf' => [
                    'id' => 1,
                    'name' => 'QCF V2 Madinah',
                    'page' => $page,
                    'font' => $this->font($page),
                ],
                'data' => $data,
            ]);
        } catch (Throwable $error) {
            report($error);

            return response()->json([
                'success' => false,
                'message' => 'Gagal mengambil halaman mushaf.',
            ], 502);
        }
    }

    /**
     * Font QCF V2 berbeda untuk setiap halaman. Aplikasi mengunduhnya langsung
     * dari CDN provider: lisensinya melarang berkas font ditawarkan terpisah
     * lewat API sendiri, jadi backend hanya memberi URL-nya. TTF dipakai karena
     * Flutter tidak dapat memuat WOFF/WOFF2.
     */
    private function font(int $page): array
    {
        return [
            'format' => 'ttf',
            'url' => rtrim(config('services.quran_foundation.font_base_url'), '/')
                . "/quran/hafs/v2/ttf/p{$page}.ttf",
            'attribution' => 'Quran fonts provided by Quran Foundation.',
        ];
    }
}
