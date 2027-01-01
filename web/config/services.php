<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'salima' => [
        // Email yang tampil di Kebijakan Privasi dan Ketentuan Penggunaan.
        // Tanpa ini, kedua halaman tidak dibuka.
        'contact_email' => env('SALIMA_CONTACT_EMAIL'),
    ],

    'google' => [
        // Client ID jenis "Web application". Aplikasi Android memintanya dari
        // backend, dan token login harus ditujukan ke ID ini. Bukan rahasia.
        'client_id' => env('GOOGLE_CLIENT_ID'),
    ],

    'quran_foundation' => [
        'environment' => env('QF_ENV', 'prelive'),

        // Batas request per menit per IP untuk seluruh endpoint /quran.
        'rate_limit' => env('QF_RATE_LIMIT', 120),

        'client_id' => env('QF_CLIENT_ID'),

        'client_secret' => env('QF_CLIENT_SECRET'),

        'auth_base_url' => env('QF_ENV', 'prelive') === 'production'
            ? 'https://oauth2.quran.foundation'
            : 'https://prelive-oauth2.quran.foundation',

        'api_base_url' => env('QF_ENV', 'prelive') === 'production'
            ? 'https://apis.quran.foundation'
            : 'https://apis-prelive.quran.foundation',

        // Host untuk URL audio ayat yang relatif, sesuai dokumentasi provider.
        'verse_audio_base_url' => 'https://verses.quran.foundation',

        // False menghapus semua unduhan murottal di HP pengguna saat aplikasinya
        // terhubung. Wajib dipakai jika Quran Foundation memintanya atau akses
        // API berakhir (ketentuan 3.1 e).
        'audio_downloads' => env('QF_AUDIO_DOWNLOADS', true),

        // CDN font mushaf, sesuai dokumentasi provider.
        'font_base_url' => 'https://verses.quran.foundation/fonts',

        // ID terjemahan yang diindeks untuk pencarian; yang pertama adalah default.
        // 134 Indonesia (King Fahad Quran Complex), 33 Indonesia (Kemenag),
        // 39 Melayu (Basmeih), 85 Inggris (Abdel Haleem).
        'search_translations' => [134, 33, 39, 85],
    ],

];
