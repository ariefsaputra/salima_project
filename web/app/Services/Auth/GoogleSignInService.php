<?php

namespace App\Services\Auth;

use App\Models\User;
use App\Services\Me\QuranProgressService;
use App\Services\Me\QuranReadingService;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;

class GoogleSignInService
{
    public function __construct(
        private readonly QuranReadingService $reading,
        private readonly QuranProgressService $progress,
    ) {}

    /**
     * Mengembalikan akun Salima milik $identity.
     *
     * Tamu yang belum punya akun Google di Salima menjadi akun itu, dengan
     * datanya tetap di tempat. Jika akunnya sudah ada, misalnya dari HP lain,
     * data tamu digabungkan ke sana lalu akun tamunya dihapus.
     */
    public function signIn(GoogleIdentity $identity, ?User $guest): User
    {
        // Diulang karena dua login pertama yang bersamaan bisa saling mendahului.
        return retry(
            2,
            fn () => DB::transaction(fn () => $this->link($identity, $guest), attempts: 2),
            when: fn ($error) => $error instanceof UniqueConstraintViolationException,
        );
    }

    private function link(GoogleIdentity $identity, ?User $guest): User
    {
        // Dibaca ulang dan dikunci: tamu ini mungkin baru saja login lewat
        // permintaan lain, atau sedang mengirim bookmark.
        $guest = $guest === null ? null : User::query()->lockForUpdate()->find($guest->id);
        $guest = $guest?->isGuest() ? $guest : null;
        $user = User::query()->where('google_id', $identity->id)->lockForUpdate()->first();

        if ($user !== null && $guest !== null) {
            $this->reading->copy($guest, $user);
            $this->progress->copy($guest, $user);
            $guest->tokens()->delete();
            $guest->delete();
        }

        $user ??= $guest ?? new User;

        if ($identity->email !== null) {
            // Alamat yang berpindah pemilik mengikuti keterangan Google terbaru.
            User::query()
                ->where('email', $identity->email)
                ->when($user->exists, fn ($query) => $query->whereKeyNot($user->id))
                ->update(['email' => null]);
        }

        $user->fill([
            'google_id' => $identity->id,
            'name' => $identity->name,
            'email' => $identity->email,
        ])->save();

        return $user;
    }
}
