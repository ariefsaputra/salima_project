<?php

/*
| Kitab tafsir yang ditawarkan aplikasi, sesuai urutan tampil.
|
| `resource` adalah ID di katalog resources/tafsirs Quran Foundation, atau key
| terjemahan di QuranEnc. `slug` dicocokkan dengan jawaban Quran Foundation,
| supaya isi kitab lain tidak pernah tampil dengan nama kitab ini.
*/
return [

    'quranenc_base_url' => 'https://quranenc.com',

    'kitabs' => [
        'mukhtashar-id' => [
            'name' => 'Al-Mukhtashar',
            'author' => 'Markaz Tafsir Riyadh',
            'language' => 'id',
            'provider' => 'quranenc',
            'resource' => 'indonesian_mokhtasar',
            // Dari quranenc.com/id/browse/indonesian_mokhtasar, dicek 30 Desember 2026.
            'version' => '1.0.0',
        ],
        'ibnu-katsir-en' => [
            'name' => 'Tafsir Ibnu Katsir (ringkasan)',
            'author' => 'Imam Ibnu Katsir (w. 774 H)',
            'language' => 'en',
            'provider' => 'quran_foundation',
            'resource' => 169,
            'slug' => 'en-tafisr-ibn-kathir',
        ],
        'ibnu-katsir-ar' => [
            'name' => 'Tafsir Ibnu Katsir',
            'author' => 'Imam Ibnu Katsir (w. 774 H)',
            'language' => 'ar',
            'provider' => 'quran_foundation',
            'resource' => 14,
            'slug' => 'ar-tafsir-ibn-kathir',
        ],
        'as-sadi-ar' => [
            'name' => 'Tafsir As-Sa\'di',
            'author' => 'Syaikh Abdurrahman As-Sa\'di (w. 1376 H)',
            'language' => 'ar',
            'provider' => 'quran_foundation',
            'resource' => 91,
            'slug' => 'ar-tafseer-al-saddi',
        ],
        'al-qurthubi-ar' => [
            'name' => 'Tafsir Al-Qurthubi',
            'author' => 'Imam Al-Qurthubi (w. 671 H)',
            'language' => 'ar',
            'provider' => 'quran_foundation',
            'resource' => 90,
            'slug' => 'ar-tafseer-al-qurtubi',
        ],
        'ath-thabari-ar' => [
            'name' => 'Tafsir Ath-Thabari',
            'author' => 'Imam Ath-Thabari (w. 310 H)',
            'language' => 'ar',
            'provider' => 'quran_foundation',
            'resource' => 15,
            'slug' => 'ar-tafsir-al-tabari',
        ],
    ],

];
