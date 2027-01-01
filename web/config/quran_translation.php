<?php

/*
| Ayat sifat Allah yang ditakwil terjemahan King Fahad (134). Diputuskan
| 1 Januari 2027: teksnya diganti dengan terjemahan lain yang mempertahankan
| lafaz ayat, dan yang belum punya pengganti diberi catatan.
|
| `original` adalah teks persis di QuranEnc, jika `text` berbeda darinya. Yang
| diubah hanya tanda hubung sisa cetakan ("men-dirikan") dan "(pengawasan)".
| Ketentuan QuranEnc melarang perubahan, jadi perlu izin mereka sebelum rilis.
| Daftar dan catatannya belum diperiksa ustadz.
|
| Setelah mengubah teks, buat ulang audionya: tools/audio_terjemahan/pengganti.py
*/
return [

    'resource_id' => 134,

    'sources' => [
        'saadi' => [
            // Terjemahan ayat di dalam kitabnya, dipotong per ayat.
            'name' => 'Tafsir As-Sa\'di berbahasa Indonesia',
            'publisher' => 'QuranEnc.com',
            'url' => 'https://quranenc.com/id/browse/indonesian_saadi',
            'version' => '1.0.0',
        ],
        'sabiq' => [
            'name' => 'Sabiq',
            'publisher' => 'QuranEnc.com',
            'url' => 'https://quranenc.com/id/browse/indonesian_sabiq',
            'version' => '1.1.3',
        ],
    ],

    'replacements' => [
        '2:272' => [
            'source' => 'sabiq',
            'text' => 'Bukanlah kewajibanmu (Muhammad) menjadikan mereka mendapat petunjuk, tetapi Allah-lah yang memberi petunjuk kepada siapa yang Dia kehendaki. Apa pun harta yang kamu infakkan, maka (kebaikannya) untuk dirimu sendiri. Dan janganlah kamu berinfak melainkan karena mencari wajah Allah. Dan apa pun harta yang kamu infakkan, niscaya kamu akan diberi (pahala) secara penuh dan kamu tidak akan dizalimi (dirugikan).',
        ],
        '6:52' => [
            'source' => 'saadi',
            'original' => 'Dan janganlah kamu mengusir orang-orang yang me-nyeru Tuhannya di pagi hari dan di petang hari, sedang mereka menghendaki WajahNya. Kamu tidak memikul tanggung jawab sedikit pun terhadap perbuatan mereka, dan mereka pun tidak memikul tanggung jawab sedikit pun terhadap perbuatanmu, yang menyebabkan kamu (berhak) mengusir mereka, sehingga kamu termasuk orang-orang yang zhalim.',
            'text' => 'Dan janganlah kamu mengusir orang-orang yang menyeru Tuhannya di pagi hari dan di petang hari, sedang mereka menghendaki WajahNya. Kamu tidak memikul tanggung jawab sedikit pun terhadap perbuatan mereka, dan mereka pun tidak memikul tanggung jawab sedikit pun terhadap perbuatanmu, yang menyebabkan kamu (berhak) mengusir mereka, sehingga kamu termasuk orang-orang yang zhalim.',
        ],
        '11:37' => [
            'source' => 'saadi',
            'original' => 'Dan buatlah bahtera itu dengan mata (pengawasan) dan petunjuk wahyu Kami, dan janganlah kamu bi-carakan dengan Aku tentang orang-orang yang zhalim itu; sesung-guhnya mereka itu akan ditenggelamkan.',
            'text' => 'Dan buatlah bahtera itu dengan mata dan petunjuk wahyu Kami, dan janganlah kamu bicarakan dengan Aku tentang orang-orang yang zhalim itu; sesungguhnya mereka itu akan ditenggelamkan.',
        ],
        '13:22' => [
            'source' => 'saadi',
            'original' => 'Dan orang-orang yang sabar karena mencari Wajah Rabbnya, men-dirikan shalat, dan menafkahkan sebagian rizki yang Kami berikan kepada mereka, secara sembunyi atau terang-terangan serta menolak kejahatan dengan kebaikan; orang-orang itulah yang mendapat tempat kesudahan (yang baik).',
            'text' => 'Dan orang-orang yang sabar karena mencari Wajah Rabbnya, mendirikan shalat, dan menafkahkan sebagian rizki yang Kami berikan kepada mereka, secara sembunyi atau terang-terangan serta menolak kejahatan dengan kebaikan; orang-orang itulah yang mendapat tempat kesudahan (yang baik).',
        ],
        '20:39' => [
            'source' => 'saadi',
            'original' => 'Letakkanlah dia (Musa) di dalam peti, kemudian lemparkanlah dia ke sungai (Nil), maka pasti sungai itu akan membawanya ke tepi, supaya diambil oleh (Fir\'aun) musuhKu dan musuhnya; Dan Aku telah melimpahkan kepadamu kasih sayang yang datang dariKu; dan supaya kamu diasuh di bawah (pengawasan) MataKu.',
            'text' => 'Letakkanlah dia (Musa) di dalam peti, kemudian lemparkanlah dia ke sungai (Nil), maka pasti sungai itu akan membawanya ke tepi, supaya diambil oleh (Fir\'aun) musuhKu dan musuhnya; Dan Aku telah melimpahkan kepadamu kasih sayang yang datang dariKu; dan supaya kamu diasuh di bawah MataKu.',
        ],
        '30:38' => [
            'source' => 'saadi',
            'original' => 'Maka berikanlah pada kerabat yang terdekat akan haknya, pada fakir miskin dan orang-orang yang dalam perjalanan. Itu lebih baik bagi orang-orang yang mencari Wajah Allah; dan me-rekalah orang-orang yang beruntung.',
            'text' => 'Maka berikanlah pada kerabat yang terdekat akan haknya, pada fakir miskin dan orang-orang yang dalam perjalanan. Itu lebih baik bagi orang-orang yang mencari Wajah Allah; dan merekalah orang-orang yang beruntung.',
        ],
        '30:39' => [
            'source' => 'saadi',
            'original' => 'Dan suatu riba (tambahan) yang kamu berikan agar dia menambah pada harta manusia, maka riba itu tidak bertambah pada sisi Allah. Dan apa yang kamu be-rikan berupa zakat yang kamu maksudkan untuk mencari Wajah Allah, maka merekalah orang-orang yang melipat gandakan.',
            'text' => 'Dan suatu riba (tambahan) yang kamu berikan agar dia menambah pada harta manusia, maka riba itu tidak bertambah pada sisi Allah. Dan apa yang kamu berikan berupa zakat yang kamu maksudkan untuk mencari Wajah Allah, maka merekalah orang-orang yang melipat gandakan.',
        ],
        '36:71' => [
            'source' => 'sabiq',
            'text' => 'Dan tidakkah mereka melihat bahwa Kami telah menciptakan hewan ternak untuk mereka, yaitu sebagian dari apa yang telah Kami ciptakan dengan tangan Kami, lalu mereka menguasainya?',
        ],
        '52:48' => [
            'source' => 'saadi',
            'original' => 'Dan ber-sabarlah dalam menunggu ketetapan Rabbmu, maka sesungguhnya kamu berada dalam (pengawasan) Mata Kami, dan bertasbihlah memuji Rabbmu ketika engkau bangun',
            'text' => 'Dan bersabarlah dalam menunggu ketetapan Rabbmu, maka sesungguhnya kamu berada dalam Mata Kami, dan bertasbihlah memuji Rabbmu ketika engkau bangun',
        ],
        '54:14' => [
            'source' => 'saadi',
            'original' => 'yang berlayar dengan (pengawasan) Mata Kami sebagai balasan bagi orang-orang yang diingkari (Nuh).',
            'text' => 'yang berlayar dengan Mata Kami sebagai balasan bagi orang-orang yang diingkari (Nuh).',
        ],
        '92:20' => [
            'source' => 'sabiq',
            'text' => 'tetapi (dia memberikan itu semata-mata) karena mencari wajah Tuhannya Yang Mahatinggi.',
        ],
    ],

    'notes' => [
        '18:28' => 'Catatan Salima: lafaz Arabnya "wajhahu", artinya "wajah-Nya".',
        '23:27' => 'Catatan Salima: lafaz Arabnya "bi-a\'yuninā", artinya "dengan mata Kami".',
        '76:9' => 'Catatan Salima: lafaz Arabnya "li-wajhillāh", artinya "karena wajah Allah".',
    ],

];
