<?php

namespace App\Http\Controllers\Api\V1\Me;

use App\Http\Controllers\Controller;
use App\Models\QuranLastRead;
use App\Rules\ClientTimestamp;
use App\Rules\ExistingVerseKey;
use App\Services\Me\QuranReadingService;
use App\Services\Quran\VerseKey;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LastReadController extends Controller
{
    public function __construct(
        private readonly QuranReadingService $reading
    ) {}

    /**
     * GET /me/quran/last-read
     *
     * data bernilai null bila pengguna belum pernah membaca.
     */
    public function show(Request $request): JsonResponse
    {
        return $this->respond($this->reading->lastRead($request->user()));
    }

    /**
     * PUT /me/quran/last-read
     *
     * Mengembalikan posisi yang berlaku, yaitu posisi lama bila lebih baru.
     */
    public function update(Request $request): JsonResponse
    {
        $data = $request->validate([
            'verse_key' => ['required', new ExistingVerseKey],
            'page_number' => ['nullable', 'integer', 'between:1,604'],
            'updated_at' => ['sometimes', new ClientTimestamp],
        ]);

        return $this->respond($this->reading->saveLastRead(
            $request->user(),
            VerseKey::tryParse($data['verse_key']),
            isset($data['page_number']) ? (int) $data['page_number'] : null,
            $data['updated_at'] ?? null
        ));
    }

    private function respond(?QuranLastRead $lastRead): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $lastRead === null ? null : [
                'verse_key' => $lastRead->verseKey(),
                'chapter_id' => $lastRead->chapter_id,
                'verse_number' => $lastRead->verse_number,
                'page_number' => $lastRead->page_number,
                'updated_at' => $lastRead->changed_at->utc()->format('Y-m-d\TH:i:s.v\Z'),
            ],
        ]);
    }
}
