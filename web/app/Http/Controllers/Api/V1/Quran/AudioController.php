<?php

namespace App\Http\Controllers\Api\V1\Quran;

use App\Exceptions\AudioNotFoundException;
use App\Http\Controllers\Controller;
use App\Services\Quran\QuranAudioService;
use Illuminate\Http\JsonResponse;
use Throwable;

class AudioController extends Controller
{
    public function __construct(
        private readonly QuranAudioService $audio
    ) {}

    /**
     * GET /quran/chapter-reciters/{id}/chapters/{chapter}
     */
    public function chapter(int $id, int $chapter): JsonResponse
    {
        return $this->invalidChapter($chapter)
            ?? $this->respond(fn () => $this->audio->chapter($id, $chapter));
    }

    /**
     * GET /quran/recitations/{id}/chapters/{chapter}/verses
     */
    public function chapterVerses(int $id, int $chapter): JsonResponse
    {
        return $this->invalidChapter($chapter)
            ?? $this->respond(fn () => $this->audio->chapterVerses($id, $chapter));
    }

    /**
     * GET /quran/recitations/{id}/chapters/{chapter}/downloads
     */
    public function downloads(int $id, int $chapter): JsonResponse
    {
        return $this->invalidChapter($chapter)
            ?? $this->respond(fn () => $this->audio->downloads($id, $chapter));
    }

    /**
     * GET /quran/recitations/{id}/verses/{verseKey}
     */
    public function verse(int $id, string $verseKey): JsonResponse
    {
        if (!preg_match('/^([1-9][0-9]{0,2}):[1-9][0-9]{0,2}$/', $verseKey, $matches)) {
            return $this->error('Format verse key tidak valid. Contoh: 2:255.', 422);
        }

        return $this->invalidChapter((int) $matches[1])
            ?? $this->respond(fn () => $this->audio->verse($id, $verseKey));
    }

    private function invalidChapter(int $chapter): ?JsonResponse
    {
        return $chapter < 1 || $chapter > 114
            ? $this->error('Nomor surah harus antara 1 sampai 114.', 422)
            : null;
    }

    private function respond(callable $fetch): JsonResponse
    {
        try {
            $data = $fetch();
        } catch (AudioNotFoundException $error) {
            return $this->error($error->getMessage(), 404);
        } catch (Throwable $error) {
            report($error);

            return $this->error('Gagal mengambil audio Quran.', 502);
        }

        return response()->json([
            'success' => true,
            'provider' => 'quran_foundation',
            'data' => $data,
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
