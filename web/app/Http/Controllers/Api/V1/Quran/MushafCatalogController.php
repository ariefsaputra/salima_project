<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Http\Controllers\Controller;
use App\Models\QuranMushaf;
use Illuminate\Http\JsonResponse;

class MushafCatalogController extends Controller
{
    /**
     * List available Mushaf catalogs.
     */
    public function index(): JsonResponse
    {
        $mushafs = QuranMushaf::withCount(['pages as synced_pages_count'])
            ->get()
            ->map(fn($mushaf) => $this->formatMushaf($mushaf));

        return response()->json([
            'success' => true,
            'data' => $mushafs,
        ]);
    }

    /**
     * Show Mushaf detail.
     */
    public function show(int $id): JsonResponse
    {
        $mushaf = QuranMushaf::withCount([
            'pages as synced_pages_count'
        ])
            ->where('provider_mushaf_id', $id)
            ->firstOrFail();

        return response()->json([
            'success' => true,
            'data' => $this->formatMushaf($mushaf),
        ]);
    }

    /**
     * List pages of a Mushaf.
     */
    public function pages(int $id): JsonResponse
    {
        $mushaf = QuranMushaf::where(
            'provider_mushaf_id',
            $id
        )->firstOrFail();

        $pages = $mushaf->pages()
            ->orderBy('page_number')
            ->paginate(50);

        return response()->json([
            'success' => true,
            'data' => $pages,
        ]);
    }

    /**
     * Show a specific page mapping.
     */
    public function page(int $id, int $page): JsonResponse
    {
        $mushaf = QuranMushaf::where(
            'provider_mushaf_id',
            $id
        )->firstOrFail();

        $pageData = $mushaf->pages()
            ->where('page_number', $page)
            ->firstOrFail();

        return response()->json([
            'success' => true,
            'data' => $pageData,
        ]);
    }

    /**
     * Format Mushaf response.
     */
    private function formatMushaf(QuranMushaf $mushaf): array
    {
        $syncedPages = (int) $mushaf->synced_pages_count;
        $expectedPages = (int) $mushaf->pages_count;

        return [
            'id' => $mushaf->provider_mushaf_id,
            'name' => $mushaf->name,
            'description' => $mushaf->description,

            'pages_count' => $expectedPages,
            'synced_pages_count' => $syncedPages,

            'sync_status' => $syncedPages >= $expectedPages
                ? 'complete'
                : 'partial',

            'lines_per_page' => $mushaf->lines_per_page,
            'default_font_name' => $mushaf->default_font_name,
            'mapping_mode' => $mushaf->mapping_mode,

            'qirat' => [
                'id' => $mushaf->qirat_id,
                'name' => $mushaf->qirat_name,
            ],
        ];
    }
}
