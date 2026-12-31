<?php

namespace App\Services\Quran\Words;

use App\Services\Quran\Foundation\QuranFoundationService;
use App\Services\Quran\VerseKey;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use RuntimeException;

/**
 * Kata-kata satu ayat: teks, arti, dan cara bacanya dari Quran Foundation,
 * susunan dan akarnya dari Quranic Arabic Corpus.
 */
class WordService
{
    private const WORD_PARAMS = [
        'language' => 'id',
        'words' => 'true',
        'word_fields' => 'text_qpc_hafs',
    ];

    private const MEANING_SOURCE = ['name' => 'Quran Foundation', 'url' => 'https://quran.foundation'];

    public function __construct(
        private readonly QuranFoundationService $quran
    ) {}

    public function verse(VerseKey $verse): array
    {
        $key = "{$verse->chapter}:{$verse->verse}";
        $words = $this->providerWords($key);
        $corpus = DB::table('quran_words')
            ->where(['chapter_id' => $verse->chapter, 'verse_number' => $verse->verse])
            ->get()
            ->keyBy('position');

        // Nomor kata yang tidak sejajar akan menampilkan akar milik kata lain.
        if ($corpus->isNotEmpty() && $corpus->keys()->sort()->values()->all() !== array_column($words, 'position')) {
            throw new RuntimeException("Jumlah kata {$key} di provider dan korpus berbeda.");
        }

        $counts = $this->rootCounts($corpus);

        return [
            'verse_key' => $key,
            'words' => array_map(function (array $word) use ($key, $corpus, $counts) {
                $row = $corpus->get($word['position']);

                return [
                    ...$this->withoutTakwil($key, $word),
                    'segments' => $row === null ? [] : $this->segments($row->segments),
                    'base_form' => $row === null ? null : $this->baseForm($row->segments),
                    'root' => $row?->root === null ? null : [
                        'letters' => implode(' ', mb_str_split(Buckwalter::toArabic($row->root))),
                        'words_count' => $counts[$row->root],
                    ],
                ];
            }, $words),
            'sources' => [
                'meaning' => self::MEANING_SOURCE,
                'composition' => config('quran_words.source'),
                'composition_text' => config('quran_words.text_source'),
            ],
        ];
    }

    /**
     * Arti setiap kata untuk sebagian ayat satu surah, tanpa susunan dan akar.
     * Paginasinya sama dengan verses/by-chapter, supaya keduanya bisa dipasangkan.
     */
    public function chapter(int $chapter, int $page, int $perPage): array
    {
        $cacheKey = $this->quran->cacheKey("quran:chapter-words:v1:{$chapter}:{$perPage}:{$page}");
        $data = Cache::get($cacheKey);

        if ($data === null) {
            $response = $this->quran->get("verses/by_chapter/{$chapter}", [
                ...self::WORD_PARAMS,
                'page' => $page,
                'per_page' => $perPage,
            ]);
            $data = [
                'verses' => array_map(fn (array $verse) => [
                    'verse_key' => $verse['verse_key'],
                    'words' => $this->normalize($verse['words'] ?? []),
                ], $response['verses'] ?? []),
                'pagination' => $response['pagination'] ?? null,
            ];

            // Kosong berarti surahnya belum ada di provider, jadi dicoba lagi nanti.
            if ($data['verses'] !== []) {
                Cache::put($cacheKey, $data, now()->addDays(30));
            }
        }

        return [
            'chapter' => $chapter,
            // Disaring setelah cache, supaya perubahan daftar langsung berlaku.
            'verses' => array_map(fn (array $verse) => [
                ...$verse,
                'words' => array_map(
                    fn (array $word) => $this->withoutTakwil($verse['verse_key'], $word),
                    $verse['words']
                ),
            ], $data['verses']),
            'pagination' => $data['pagination'],
            'sources' => ['meaning' => self::MEANING_SOURCE],
        ];
    }

    private function withoutTakwil(string $verseKey, array $word): array
    {
        $isHidden = in_array("{$verseKey}:{$word['position']}", config('quran_words.hidden_meanings'), true);

        return [
            ...$word,
            'meaning' => $isHidden ? null : $word['meaning'],
            'is_meaning_hidden' => $isHidden,
        ];
    }

    private function providerWords(string $key): array
    {
        return Cache::remember(
            $this->quran->cacheKey("quran:words:v1:{$key}"),
            now()->addDays(30),
            function () use ($key) {
                $words = $this->normalize(
                    $this->quran->get("verses/by_key/{$key}", self::WORD_PARAMS)['verse']['words'] ?? []
                );

                if ($words === []) {
                    throw new RuntimeException("Provider tidak mengirim kata untuk {$key}.");
                }

                return $words;
            }
        );
    }

    /** Kata provider tanpa nomor ayat, dalam bentuk yang dikirim ke aplikasi. */
    private function normalize(array $words): array
    {
        $words = array_filter($words, fn (array $word) => $word['char_type_name'] === 'word');

        return array_values(array_map(fn (array $word) => [
            'position' => $word['position'],
            'text' => $word['text_qpc_hafs'],
            'transliteration' => $word['transliteration']['text'] ?? null,
            // Provider beralih ke bahasa Inggris jika artinya tidak ada.
            'meaning' => ($word['translation']['language_name'] ?? null) === 'indonesian'
                ? $word['translation']['text']
                : null,
        ], $words));
    }

    private function segments(string $json): array
    {
        return array_values(array_map(
            fn (array $segment) => [
                'text' => Buckwalter::toArabic($segment['form']),
                'type' => match ($segment['features'][0]) {
                    'PREFIX' => 'prefix',
                    'SUFFIX' => 'suffix',
                    default => 'stem',
                },
                'label' => SegmentLabel::for($segment['tag'], $segment['features']),
            ],
            // Sebagian kata ganti tersirat tidak punya bentuk tertulis.
            array_filter(
                json_decode($json, true, flags: JSON_THROW_ON_ERROR),
                fn (array $segment) => $segment['form'] !== ''
            )
        ));
    }

    /** Bentuk kamus (lemma) dari kata yang punya akar, misalnya ٱسْم untuk بِسْمِ. */
    private function baseForm(string $json): ?string
    {
        foreach (json_decode($json, true, flags: JSON_THROW_ON_ERROR) as $segment) {
            $features = implode('|', $segment['features']);

            if (str_contains($features, 'ROOT:') && preg_match('/LEM:([^|]+)/', $features, $match)) {
                // Angka di akhir membedakan lemma yang ejaannya sama.
                return Buckwalter::toArabic(rtrim($match[1], '0123456789'));
            }
        }

        return null;
    }

    /** Banyaknya kata di seluruh Al-Qur'an untuk setiap akar di ayat ini. */
    private function rootCounts(Collection $corpus): array
    {
        $roots = $corpus->pluck('root')->filter()->unique()->values();

        // Dihitung di PHP karena collation MySQL menganggap "s" dan "S" sama,
        // padahal di Buckwalter keduanya huruf yang berbeda.
        return DB::table('quran_words')->whereIn('root', $roots)->pluck('root')->countBy()->all();
    }
}
