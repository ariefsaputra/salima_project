<?php

namespace App\Services\Me;

use App\Models\QuranBookmark;
use App\Models\QuranLastRead;
use App\Models\User;
use App\Services\Quran\VerseKey;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Bookmark dan posisi terakhir baca milik satu pengguna.
 *
 * Aplikasi bekerja offline, jadi perubahan bisa tiba terlambat atau berulang.
 * Untuk setiap data, perubahan dengan waktu terbaru yang menang.
 */
class QuranReadingService
{
    /**
     * @return Collection<int, QuranBookmark>
     */
    public function bookmarks(User $user): Collection
    {
        return QuranBookmark::query()
            ->where('user_id', $user->id)
            ->where('is_deleted', false)
            ->orderByDesc('changed_at')
            ->orderByDesc('id')
            ->get();
    }

    /**
     * @param  list<array{verse_key: string, deleted?: bool, updated_at?: ?string}>  $changes  sudah tervalidasi
     */
    public function applyBookmarkChanges(User $user, array $changes): void
    {
        if ($changes === []) {
            return;
        }

        $this->serialized($user, function () use ($user, $changes): void {
            // Simpan waktu terakhir per ayat, termasuk bookmark yang sudah dihapus.
            $latest = QuranBookmark::query()
                ->where('user_id', $user->id)
                ->whereIn('chapter_id', array_unique(array_map(
                    fn (array $change) => VerseKey::tryParse($change['verse_key'])->chapter,
                    $changes
                )))
                ->get()
                ->mapWithKeys(fn (QuranBookmark $bookmark) => [$bookmark->verseKey() => $bookmark->changed_at])
                ->all();

            $rows = [];

            foreach ($changes as $change) {
                $key = $change['verse_key'];
                $changedAt = $this->changedAt($change['updated_at'] ?? null);

                if (isset($latest[$key]) && $changedAt->lt($latest[$key])) {
                    continue;
                }

                $latest[$key] = $changedAt;
                $verse = VerseKey::tryParse($key);
                $rows[$key] = [
                    'user_id' => $user->id,
                    'chapter_id' => $verse->chapter,
                    'verse_number' => $verse->verse,
                    'is_deleted' => (bool) ($change['deleted'] ?? false),
                    'changed_at' => $changedAt->format('Y-m-d H:i:s.v'),
                ];
            }

            QuranBookmark::query()->upsert(
                array_values($rows),
                ['user_id', 'chapter_id', 'verse_number'],
                ['is_deleted', 'changed_at']
            );
        });
    }

    public function bookmark(User $user, VerseKey $verse): ?QuranBookmark
    {
        return QuranBookmark::query()
            ->where('user_id', $user->id)
            ->where('chapter_id', $verse->chapter)
            ->where('verse_number', $verse->verse)
            ->first();
    }

    public function lastRead(User $user): ?QuranLastRead
    {
        return QuranLastRead::query()->find($user->id);
    }

    public function saveLastRead(User $user, VerseKey $verse, ?int $page, ?string $updatedAt): QuranLastRead
    {
        return $this->serialized($user, function () use ($user, $verse, $page, $updatedAt): QuranLastRead {
            $changedAt = $this->changedAt($updatedAt);
            $current = $this->lastRead($user);

            if ($current !== null && $changedAt->lt($current->changed_at)) {
                return $current;
            }

            $current ??= new QuranLastRead(['user_id' => $user->id]);
            $current->fill([
                'chapter_id' => $verse->chapter,
                'verse_number' => $verse->verse,
                'page_number' => $page,
                'changed_at' => $changedAt,
            ])->save();

            return $current;
        });
    }

    /**
     * Menyalin data $from ke $to. Penghapusan tidak ikut disalin, karena
     * $from tidak pernah melihat bookmark milik $to.
     */
    public function copy(User $from, User $to): void
    {
        $this->applyBookmarkChanges($to, $this->bookmarks($from)->map(fn (QuranBookmark $bookmark) => [
            'verse_key' => $bookmark->verseKey(),
            'updated_at' => $bookmark->changed_at->format('Y-m-d\TH:i:s.vP'),
        ])->all());

        if ($last = $this->lastRead($from)) {
            $this->saveLastRead(
                $to,
                VerseKey::tryParse("{$last->chapter_id}:{$last->verse_number}"),
                $last->page_number,
                $last->changed_at->format('Y-m-d\TH:i:s.vP'),
            );
        }
    }

    /**
     * Jam HP yang terlalu maju dibatasi ke waktu server. Jika tidak, perubahan
     * itu akan mengalahkan semua perubahan berikutnya.
     */
    private function changedAt(?string $value): CarbonImmutable
    {
        $now = CarbonImmutable::now();

        if ($value !== null) {
            $given = CarbonImmutable::parse($value)->setTimezone($now->getTimezone());
            $now = $given->lt($now) ? $given : $now;
        }

        // Samakan dengan presisi kolom agar perubahan yang dikirim ulang tetap setara.
        return $now->startOfMillisecond();
    }

    /**
     * Kunci baris pengguna agar dua perangkat tidak menulis bersamaan.
     *
     * @template T
     *
     * @param  callable(): T  $write
     * @return T
     */
    private function serialized(User $user, callable $write): mixed
    {
        return DB::transaction(function () use ($user, $write) {
            User::query()->whereKey($user->id)->lockForUpdate()->firstOrFail();

            return $write();
        });
    }
}
