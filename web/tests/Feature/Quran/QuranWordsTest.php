<?php

namespace Tests\Feature\Quran;

use App\Services\Quran\Words\WordImporter;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class QuranWordsTest extends TestCase
{
    use RefreshDatabase;

    private const URL = '/api/v1/quran/verses/%s/words';

    /** Format berkas Quranic Arabic Corpus 0.4, hanya beberapa kata. */
    private const CORPUS = <<<'TXT'
        # Quranic Arabic Corpus (Version 0.4)
        LOCATION	FORM	TAG	FEATURES
        (1:1:1:1)	bi	P	PREFIX|bi+
        (1:1:1:2)	somi	N	STEM|POS:N|LEM:{som|ROOT:smw|M|GEN
        (1:1:2:1)	{ll~ahi	PN	STEM|POS:PN|LEM:{ll~ah|ROOT:Alh|GEN
        (92:20:1:1)	<il~aA	RES	STEM|POS:RES|LEM:<il~aA
        (92:20:2:1)	{botigaA^'a	N	STEM|POS:N|VN|(VIII)|LEM:{botigaA^'|ROOT:bgy|M|ACC
        (92:20:3:1)	wajohi	N	STEM|POS:N|LEM:wajoh|ROOT:wjh|M|GEN
        (92:20:4:1)	rab~i	N	STEM|POS:N|LEM:rab~|ROOT:rbb|M|GEN
        (92:20:4:2)	hi	PRON	SUFFIX|PRON:3MS
        (112:4:1:1)	yusam~iy	V	STEM|POS:V|IMPF|(II)|LEM:sam~aY|ROOT:smw|3MS
        (112:4:2:1)	Samot	N	STEM|POS:N|LEM:Samot|ROOT:Smw|M|GEN
        TXT;

    private string $corpus;

    protected function setUp(): void
    {
        parent::setUp();

        $this->corpus = tempnam(sys_get_temp_dir(), 'korpus');
        $this->write(self::CORPUS);
        config([
            'quran_words.corpus_path' => $this->corpus,
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
        ]);
    }

    protected function tearDown(): void
    {
        unlink($this->corpus);

        parent::tearDown();
    }

    private function write(string $text): void
    {
        file_put_contents($this->corpus, $text);
    }

    private function import(): void
    {
        app(WordImporter::class)->import(expected: 8);
    }

    private function word(int $position, string $text, string $meaning, string $language = 'indonesian'): array
    {
        return [
            'id' => $position,
            'position' => $position,
            'char_type_name' => 'word',
            'text_qpc_hafs' => $text,
            'translation' => ['text' => $meaning, 'language_name' => $language],
            'transliteration' => ['text' => "latin {$position}", 'language_name' => 'english'],
        ];
    }

    private function fakeProvider(array $words, int $status = 200): void
    {
        $end = ['char_type_name' => 'end', 'text_qpc_hafs' => '١', 'translation' => ['text' => '(1)']]
            + $this->word(count($words) + 1, '', '');

        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            'api.test/*' => Http::response(['verse' => ['words' => [...$words, $end]]], $status),
        ]);
    }

    public function test_word_is_split_into_its_parts(): void
    {
        $this->import();
        $this->fakeProvider([$this->word(1, 'بِسۡمِ', 'dengan nama'), $this->word(2, 'ٱللَّهِ', 'Allah')]);

        $this->getJson(sprintf(self::URL, '1:1'))
            ->assertOk()
            ->assertJsonPath('data.verse_key', '1:1')
            ->assertJsonCount(2, 'data.words')
            ->assertJsonPath('data.words.0', [
                'position' => 1,
                'text' => 'بِسۡمِ',
                'transliteration' => 'latin 1',
                'meaning' => 'dengan nama',
                'is_meaning_hidden' => false,
                'segments' => [
                    ['text' => 'بِ', 'type' => 'prefix', 'label' => 'Kata depan (huruf jar)'],
                    ['text' => 'سْمِ', 'type' => 'stem', 'label' => 'Kata benda (isim)'],
                ],
                'base_form' => 'ٱسْم',
                // "Smw" (ص م و) akar lain, jadi tidak ikut dihitung.
                'root' => ['letters' => 'س م و', 'words_count' => 2],
            ])
            ->assertJsonPath('data.sources.composition.url', 'http://corpus.quran.com');

        Http::assertSent(fn (Request $request) => ! str_contains($request->url(), 'api.test')
            || $request['language'] === 'id');
    }

    public function test_meaning_with_takwil_is_hidden_but_composition_is_kept(): void
    {
        $this->import();
        $this->fakeProvider([
            $this->word(1, 'إِلَّا', 'kecuali'),
            $this->word(2, 'ٱبۡتِغَآءَ', 'mencari'),
            $this->word(3, 'وَجۡهِ', 'keridhaan'),
            $this->word(4, 'رَبِّهِ', 'Tuhannya'),
        ]);

        $response = $this->getJson(sprintf(self::URL, '92:20'))
            ->assertOk()
            ->assertJsonPath('data.words.2.meaning', null)
            ->assertJsonPath('data.words.2.is_meaning_hidden', true)
            ->assertJsonPath('data.words.2.root.letters', 'و ج ه')
            ->assertJsonPath('data.words.0.root', null)
            ->assertJsonPath('data.words.3.segments.1.label', 'Kata ganti orang ketiga tunggal');

        $this->assertStringNotContainsString('keridhaan', $response->getContent());
    }

    public function test_english_fallback_is_not_shown_as_indonesian(): void
    {
        $this->import();
        $this->fakeProvider([$this->word(1, 'بِسۡمِ', 'In (the) name', 'english'), $this->word(2, 'ٱللَّهِ', 'Allah')]);

        $this->getJson(sprintf(self::URL, '1:1'))->assertJsonPath('data.words.0.meaning', null);
    }

    public function test_meaning_is_available_before_the_corpus_is_imported(): void
    {
        $this->fakeProvider([$this->word(1, 'بِسۡمِ', 'dengan nama')]);

        $this->getJson(sprintf(self::URL, '1:1'))
            ->assertOk()
            ->assertJsonPath('data.words.0.meaning', 'dengan nama')
            ->assertJsonPath('data.words.0.segments', [])
            ->assertJsonPath('data.words.0.root', null);
    }

    public function test_misaligned_words_are_rejected(): void
    {
        $this->import();
        $this->fakeProvider([$this->word(1, 'بِسۡمِ', 'dengan nama')]);

        $this->getJson(sprintf(self::URL, '1:1'))->assertStatus(502);
    }

    public function test_invalid_verse_and_provider_errors(): void
    {
        $this->fakeProvider([], 500);

        $this->getJson(sprintf(self::URL, '1:8'))->assertStatus(422);
        $this->getJson(sprintf(self::URL, '1:1'))
            ->assertStatus(502)
            ->assertExactJson(['success' => false, 'message' => 'Gagal mengambil susunan kata.']);
    }

    public function test_verse_missing_at_the_provider(): void
    {
        $this->fakeProvider([], 404);

        $this->getJson(sprintf(self::URL, '3:1'))->assertStatus(404);
    }

    private function fakeChapter(array $verses, int $status = 200): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            'api.test/*' => Http::response([
                'verses' => $verses,
                'pagination' => ['per_page' => 50, 'current_page' => 1, 'next_page' => null],
            ], $status),
        ]);
    }

    private function providerCalls(): int
    {
        return Http::recorded(fn (Request $request) => str_contains($request->url(), 'api.test'))->count();
    }

    public function test_chapter_words_hide_takwil_and_are_cached(): void
    {
        $this->fakeChapter([[
            'verse_key' => '92:20',
            'words' => [
                $this->word(1, 'إِلَّا', 'kecuali'),
                $this->word(2, 'ٱبۡتِغَآءَ', 'mencari'),
                $this->word(3, 'وَجۡهِ', 'keridhaan'),
                ['char_type_name' => 'end'] + $this->word(4, '٢٠', '(20)'),
            ],
        ]]);

        $url = '/api/v1/quran/verses/by-chapter/92/words?per_page=50';
        $response = $this->getJson($url)
            ->assertOk()
            ->assertJsonPath('data.chapter', 92)
            ->assertJsonPath('data.verses.0.verse_key', '92:20')
            ->assertJsonCount(3, 'data.verses.0.words')
            ->assertJsonPath('data.verses.0.words.0', [
                'position' => 1,
                'text' => 'إِلَّا',
                'transliteration' => 'latin 1',
                'meaning' => 'kecuali',
                'is_meaning_hidden' => false,
            ])
            ->assertJsonPath('data.verses.0.words.2.meaning', null)
            ->assertJsonPath('data.verses.0.words.2.is_meaning_hidden', true)
            ->assertJsonPath('data.pagination.per_page', 50);
        $this->assertStringNotContainsString('keridhaan', $response->getContent());

        // Daftar yang berubah berlaku tanpa menunggu cache habis.
        config(['quran_words.hidden_meanings' => ['92:20:1']]);
        $this->getJson($url)->assertJsonPath('data.verses.0.words.0.meaning', null);

        $this->assertSame(1, $this->providerCalls());
        Http::assertSent(fn (Request $request) => str_contains($request->url(), 'verses/by_chapter/92')
            && $request['language'] === 'id' && $request['per_page'] == 50);
    }

    public function test_missing_chapter_words_are_not_cached(): void
    {
        $this->fakeChapter([]);

        foreach ([1, 2] as $calls) {
            $this->getJson('/api/v1/quran/verses/by-chapter/3/words')
                ->assertOk()
                ->assertJsonPath('data.verses', []);
            $this->assertSame($calls, $this->providerCalls());
        }
    }

    public function test_invalid_chapter_words_and_provider_errors(): void
    {
        $this->fakeChapter([], 500);

        $this->getJson('/api/v1/quran/verses/by-chapter/115/words')->assertStatus(422);
        $this->getJson('/api/v1/quran/verses/by-chapter/1/words?per_page=51')->assertStatus(422);
        $this->getJson('/api/v1/quran/verses/by-chapter/1/words')
            ->assertStatus(502)
            ->assertExactJson(['success' => false, 'message' => 'Gagal mengambil arti per kata.']);
    }

    public function test_failed_import_keeps_the_previous_words(): void
    {
        $this->import();

        // Jumlahnya bukan 77.429 kata.
        $this->artisan('quran:words-import')->assertFailed();
        $this->write(self::CORPUS . "\n(1:1:3:1) rusak");
        $this->artisan('quran:words-import')
            ->expectsOutputToContain('Baris korpus tidak dikenali')
            ->assertFailed();

        $this->assertSame(8, DB::table('quran_words')->count());
    }

    private const RELATED_URL = '/api/v1/quran/verses/%s/words/%d/related';

    public function test_related_words_share_the_root_or_the_form(): void
    {
        // Bentuk kedua hanya berbeda tanda baca, jadi termasuk kata yang sama.
        $this->write(self::CORPUS . "\n(11:41:1:1)\tbi\tP\tPREFIX|bi+"
            . "\n(11:41:1:2)\tsomi.^\tN\tSTEM|POS:N|LEM:{som|ROOT:smw|M|GEN");
        app(WordImporter::class)->import(expected: 9);
        DB::table('quran_word_texts')->insert([
            'chapter_id' => 1, 'verse_number' => 1, 'position' => 1,
            'page_number' => 1, 'text' => 'بِسۡمِ', 'meaning' => 'dengan nama',
        ]);

        $this->getJson(sprintf(self::RELATED_URL, '1:1', 1))
            ->assertOk()
            ->assertJsonPath('data.root.letters', 'س م و')
            // "Smw" di 112:4:2 akar lain.
            ->assertJsonPath('data.counts', ['root' => 3, 'form' => 2])
            ->assertJsonPath('data.words.*.verse_key', ['1:1', '11:41', '112:4'])
            ->assertJsonPath('data.words.0', [
                'verse_key' => '1:1',
                'chapter_id' => 1,
                'verse_number' => 1,
                'position' => 1,
                'page_number' => 1,
                'text' => 'بِسۡمِ',
                'meaning' => 'dengan nama',
                'is_meaning_hidden' => false,
            ])
            ->assertJsonPath('data.words.1.text', null)
            ->assertJsonPath('data.sources.composition.url', 'http://corpus.quran.com');

        $this->getJson(sprintf(self::RELATED_URL, '1:1', 1) . '?match=form')
            ->assertJsonPath('data.words.*.verse_key', ['1:1', '11:41'])
            ->assertJsonPath('data.pagination.total_records', 2);

        $this->getJson(sprintf(self::RELATED_URL, '1:1', 1) . '?per_page=2&page=2')
            ->assertJsonPath('data.words.*.verse_key', ['112:4'])
            ->assertJsonPath('data.pagination.next_page', null);
    }

    public function test_related_words_hide_takwil(): void
    {
        $this->import();
        DB::table('quran_word_texts')->insert([
            'chapter_id' => 92, 'verse_number' => 20, 'position' => 3,
            'page_number' => 596, 'text' => 'وَجۡهِ', 'meaning' => 'keridhaan',
        ]);

        $response = $this->getJson(sprintf(self::RELATED_URL, '92:20', 3))
            ->assertJsonPath('data.words.0.meaning', null)
            ->assertJsonPath('data.words.0.is_meaning_hidden', true);

        $this->assertStringNotContainsString('keridhaan', $response->getContent());
    }

    public function test_related_words_of_invalid_words(): void
    {
        $this->import();

        $this->getJson(sprintf(self::RELATED_URL, '1:8', 1))->assertStatus(422);
        $this->getJson(sprintf(self::RELATED_URL, '1:1', 1) . '?match=lain')->assertStatus(422);
        // Tanpa akar, dan kata yang tidak ada.
        $this->getJson(sprintf(self::RELATED_URL, '92:20', 1))->assertStatus(404);
        $this->getJson(sprintf(self::RELATED_URL, '1:1', 9))->assertStatus(404);
    }

    private function fakeTexts(array $words): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            'api.test/*/chapters*' => Http::response(['chapters' => [['id' => 1]]]),
            'api.test/*' => Http::response([
                'verses' => [['verse_key' => '1:1', 'words' => $words]],
                'pagination' => ['next_page' => null],
            ]),
        ]);
    }

    public function test_word_texts_are_synced_without_the_verse_number(): void
    {
        $this->import();
        $this->fakeTexts([
            ['v2_page' => 1] + $this->word(1, 'بِسۡمِ', 'dengan nama'),
            ['v2_page' => 1] + $this->word(2, 'ٱللَّهِ', 'Allah (en)', 'english'),
            ['char_type_name' => 'end'] + $this->word(3, '١', '(1)'),
        ]);

        $this->artisan('quran:word-texts-sync')
            ->expectsOutputToContain('PARSIAL: 2 dari 77429')
            ->assertSuccessful();

        $rows = DB::table('quran_word_texts')->orderBy('position')->get();
        $this->assertSame(['بِسۡمِ', 'ٱللَّهِ'], $rows->pluck('text')->all());
        $this->assertSame(['dengan nama', null], $rows->pluck('meaning')->all());
        $this->assertEquals([1, 1], $rows->pluck('page_number')->all());
    }

    public function test_misaligned_word_texts_keep_the_previous_ones(): void
    {
        $this->import();
        DB::table('quran_word_texts')->insert([
            'chapter_id' => 1, 'verse_number' => 1, 'position' => 1, 'text' => 'lama',
        ]);
        $this->fakeTexts([$this->word(1, 'بِسۡمِ', 'dengan nama')]);

        $this->artisan('quran:word-texts-sync')->assertFailed();

        $this->assertSame(['lama'], DB::table('quran_word_texts')->pluck('text')->all());
    }
}
