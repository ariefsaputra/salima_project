<?php

namespace App\Http\Controllers\Api\V1\Me;

use App\Http\Controllers\Controller;
use App\Models\QuranBookmark;
use App\Rules\ClientTimestamp;
use App\Rules\ExistingVerseKey;
use App\Services\Me\QuranReadingService;
use App\Services\Quran\VerseKey;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class BookmarkController extends Controller
{
    private const TIME_FORMAT = 'Y-m-d\TH:i:s.v\Z';

    public function __construct(
        private readonly QuranReadingService $reading
    ) {}

    /**
     * GET /me/quran/bookmarks
     */
    public function index(Request $request): JsonResponse
    {
        return $this->list($request);
    }

    /**
     * PUT /me/quran/bookmarks/{verseKey}
     */
    public function update(Request $request, string $verseKey): JsonResponse
    {
        return $this->change($request, $verseKey, false);
    }

    /**
     * DELETE /me/quran/bookmarks/{verseKey}
     */
    public function destroy(Request $request, string $verseKey): JsonResponse
    {
        return $this->change($request, $verseKey, true);
    }

    /**
     * POST /me/quran/bookmarks/sync
     *
     * Menerima perubahan yang dibuat saat offline, lalu mengembalikan seluruh
     * bookmark. Aplikasi cukup mengganti daftar lokalnya dengan hasil ini.
     */
    public function sync(Request $request): JsonResponse
    {
        $data = $request->validate([
            'changes' => ['present', 'list', 'max:500'],
            'changes.*' => ['array'],
            'changes.*.verse_key' => ['required', new ExistingVerseKey],
            'changes.*.deleted' => ['sometimes', 'boolean'],
            'changes.*.updated_at' => ['required', new ClientTimestamp],
        ]);

        $this->reading->applyBookmarkChanges($request->user(), $data['changes']);

        return $this->list($request);
    }

    private function list(Request $request): JsonResponse
    {
        $items = $this->reading->bookmarks($request->user());

        return response()->json([
            'success' => true,
            'count' => $items->count(),
            'data' => $items->map(fn (QuranBookmark $bookmark) => [
                'verse_key' => $bookmark->verseKey(),
                'chapter_id' => $bookmark->chapter_id,
                'verse_number' => $bookmark->verse_number,
                'updated_at' => $bookmark->changed_at->utc()->format(self::TIME_FORMAT),
            ]),
        ]);
    }

    private function change(Request $request, string $verseKey, bool $deleted): JsonResponse
    {
        $verse = VerseKey::tryParse($verseKey);

        if ($verse === null) {
            return response()->json([
                'success' => false,
                'message' => 'Ayat tidak ditemukan. Contoh verse key: 2:255.',
            ], 422);
        }

        $data = $request->validate(['updated_at' => ['sometimes', new ClientTimestamp]]);

        $this->reading->applyBookmarkChanges($request->user(), [[
            'verse_key' => $verseKey,
            'deleted' => $deleted,
            'updated_at' => $data['updated_at'] ?? null,
        ]]);

        // Bisa berbeda dari yang diminta bila perangkat lain punya perubahan lebih baru.
        $bookmark = $this->reading->bookmark($request->user(), $verse);

        return response()->json([
            'success' => true,
            'data' => [
                'verse_key' => $verseKey,
                'is_bookmarked' => ! $bookmark->is_deleted,
                'updated_at' => $bookmark->changed_at->utc()->format(self::TIME_FORMAT),
            ],
        ]);
    }
}
