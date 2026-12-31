<?php

return [

    // Berkas asli Quranic Arabic Corpus 0.4. Ketentuannya melarang isi berkas
    // ini diubah, dan sumber beserta tautannya harus ditampilkan di aplikasi.
    'corpus_path' => database_path('data/quranic-corpus-morphology-0.4.txt'),

    'source' => [
        'name' => 'Quranic Arabic Corpus',
        'url' => 'http://corpus.quran.com',
    ],

    // Teks Arab di dalam korpus. Ketentuannya juga meminta sumber dan tautan.
    'text_source' => [
        'name' => 'Tanzil Quran Text',
        'url' => 'http://tanzil.info',
    ],

    /*
     * Kata yang artinya tidak ditampilkan, karena arti per kata bahasa Indonesia
     * dari provider memuat takwil sifat Allah atau pilihan tafsir. Artinya
     * disembunyikan, bukan diganti. Kuncinya "surah:ayat:kata".
     *
     * Disusun dari teks provider pada 31 Desember 2026 dan belum diperiksa
     * ustadz, jadi daftar ini mungkin belum lengkap.
     */
    'hidden_meanings' => [
        // Wajah: "keridhaan", "dzat".
        '2:272:18', '6:52:9', '13:22:4', '18:28:10', '28:88:15',
        '30:38:12', '30:39:18', '55:27:2', '76:9:3', '92:20:3',
        // Tangan: "kekuasaan".
        '36:71:8',
        // Mata: "pengawasan", "pemeliharaan".
        '11:37:3', '20:39:22', '23:27:6', '52:48:5', '54:14:2',
        // Istiwa: "menuju".
        '2:29:10', '7:54:12', '10:3:12', '13:2:9', '20:5:4',
        '25:59:11', '32:4:12', '41:11:2', '57:4:10',
        // Kursi: "kekuasaan".
        '2:255:42',
    ],

];
