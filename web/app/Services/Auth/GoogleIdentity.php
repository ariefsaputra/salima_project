<?php

namespace App\Services\Auth;

/**
 * Pemilik akun Google yang tokennya sudah diperiksa.
 */
final readonly class GoogleIdentity
{
    public function __construct(
        public string $id,
        public string $name,
        /** Null jika Google belum memverifikasinya. */
        public ?string $email,
    ) {}
}
