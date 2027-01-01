<?php

namespace App\Services\Me\Concerns;

use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Aturan bersama untuk data yang dicatat HP saat offline: perubahan dengan
 * waktu terbaru yang menang.
 */
trait ResolvesClientChanges
{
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
