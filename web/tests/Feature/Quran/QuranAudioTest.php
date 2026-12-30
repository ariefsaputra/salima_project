<?php

namespace Tests\Feature\Quran;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

/**
 * Respons tiruan di sini disalin dari PRELIVE (28 Desember 2026).
 */
class QuranAudioTest extends TestCase
{
    private const CHAPTER_URL = '/api/v1/quran/chapter-reciters/7/chapters/1';

    private const VERSE_URL = '/api/v1/quran/recitations/7/verses/1:1';

    private const CHAPTER_VERSES_URL = '/api/v1/quran/recitations/7/chapters/1/verses';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.quran_foundation.environment' => 'prelive',
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
        ]);
    }

    private function fakeAudio(mixed $audio): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            // Satu closure, karena Http::fake menjalankan semua stub yang cocok.
            'api.test/*' => fn (Request $request) => match (true) {
                str_contains($request->url(), '/resources/recitations') => Http::response(['recitations' => [
                    ['id' => 7, 'reciter_name' => 'Mishari Rashid al-`Afasy', 'style' => null],
                    ['id' => 6, 'reciter_name' => 'Mahmoud Khalil Al-Husary', 'style' => null],
                ]]),
                str_contains($request->url(), '/resources/chapter_reciters') => Http::response(['reciters' => [
                    ['id' => 7, 'reciter_id' => 6, 'name' => 'Mishari Rashid al-`Afasy', 'style' => ['name' => 'Murattal']],
                    ['id' => 173, 'reciter_id' => 6, 'name' => 'Mishari Rashid al-`Afasy Streaming', 'style' => ['name' => 'Murattal']],
                ]]),
                default => is_callable($audio) ? $audio($request) : $audio,
            },
        ]);
    }

    private function verseFile(array $override = []): array
    {
        return array_merge([
            'verse_key' => '1:1',
            'duration' => 6,
            'format' => 'mp3',
            'segments' => [[0, 1, 60, 610], [1, 2, 620, 1310]],
            'url' => 'Alafasy/mp3/001001.mp3',
        ], $override);
    }

    public function test_chapter_audio_is_normalized(): void
    {
        $this->fakeAudio(Http::response(['audio_file' => [
            'id' => 911,
            'chapter_id' => 1,
            'file_size' => 793327.0,
            'format' => 'mp3',
            'audio_url' => 'https://download.quranicaudio.com/qdc/mishari_al_afasy/murattal/1.mp3',
            'duration' => 46000,
            'timestamps' => [[
                'verse_key' => '1:1',
                'timestamp_from' => 0,
                'timestamp_to' => 6090,
                'duration' => 6090,
                'segments' => [[1, 0, 580], [2, 580, 1409]],
            ]],
        ]]));

        $this->getJson(self::CHAPTER_URL)
            ->assertOk()
            ->assertExactJson([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => [
                    'reciter' => ['id' => 7, 'name' => 'Mishari Rashid al-`Afasy', 'style' => 'Murattal'],
                    'chapter' => 1,
                    'audio_url' => 'https://download.quranicaudio.com/qdc/mishari_al_afasy/murattal/1.mp3',
                    'format' => 'mp3',
                    'file_size' => 793327,
                    'duration_ms' => 46000,
                    'timestamps' => [[
                        'verse_key' => '1:1',
                        'start_ms' => 0,
                        'end_ms' => 6090,
                        'segments' => [
                            ['word_from' => 1, 'word_to' => 1, 'start_ms' => 0, 'end_ms' => 580],
                            ['word_from' => 2, 'word_to' => 2, 'start_ms' => 580, 'end_ms' => 1409],
                        ],
                    ]],
                ],
            ]);

        Http::assertSent(fn (Request $r) => str_contains($r->url(), 'chapter_recitations/7/1?segments=true'));
    }

    public function test_chapter_audio_without_optional_metadata(): void
    {
        $this->fakeAudio(Http::response(['audio_file' => [
            'audio_url' => 'https://cdn.test/1.mp3',
            'duration' => null,
            'format' => '',
        ]]));

        $this->getJson(self::CHAPTER_URL)
            ->assertOk()
            ->assertJsonPath('data.duration_ms', null)
            ->assertJsonPath('data.format', null)
            ->assertJsonPath('data.file_size', null)
            ->assertJsonPath('data.timestamps', []);
    }

    public function test_verse_audio_is_normalized(): void
    {
        $this->fakeAudio(Http::response(['audio_files' => [$this->verseFile()]]));

        $response = $this->getJson(self::VERSE_URL)
            ->assertOk()
            ->assertExactJson([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => [
                    'reciter' => ['id' => 7, 'name' => 'Mishari Rashid al-`Afasy', 'style' => null],
                    'verse_key' => '1:1',
                    'audio_url' => 'https://verses.quran.foundation/Alafasy/mp3/001001.mp3',
                    'format' => 'mp3',
                    'duration_ms' => 6000,
                    'segments' => [
                        ['word_from' => 1, 'word_to' => 1, 'start_ms' => 60, 'end_ms' => 610],
                        ['word_from' => 2, 'word_to' => 2, 'start_ms' => 620, 'end_ms' => 1310],
                    ],
                ],
            ]);

        foreach (['secret-token', 'test-client', 'test-secret'] as $secret) {
            $this->assertStringNotContainsString($secret, $response->getContent());
        }
    }

    public static function audioUrls(): array
    {
        return [
            'protocol-relative' => [
                '//mirrors.quranicaudio.com/everyayah/Husary_64kbps/001001.mp3',
                'https://mirrors.quranicaudio.com/everyayah/Husary_64kbps/001001.mp3',
            ],
            'absolut' => ['https://cdn.test/001001.mp3', 'https://cdn.test/001001.mp3'],
        ];
    }

    #[DataProvider('audioUrls')]
    public function test_provider_url_with_a_host_keeps_that_host(string $url, string $expected): void
    {
        $this->fakeAudio(Http::response(['audio_files' => [$this->verseFile(['url' => $url])]]));

        $this->getJson(self::VERSE_URL)->assertOk()->assertJsonPath('data.audio_url', $expected);
    }

    public function test_segments_accept_strings_and_skip_unusable_entries(): void
    {
        $this->fakeAudio(Http::response(['audio_files' => [
            $this->verseFile(['segments' => [['0', '2', '60', '610'], [2], [2, 3, null, 900], [2, 3, 20770, 20760], [2, 3, 80, 80]]]),
        ]]));

        $this->getJson(self::VERSE_URL)
            ->assertOk()
            ->assertJsonPath('data.segments', [
                ['word_from' => 1, 'word_to' => 2, 'start_ms' => 60, 'end_ms' => 610],
            ]);
    }

    public function test_chapter_verses_follow_pagination_in_order(): void
    {
        // Provider yang membatasi per_page ke 50.
        $this->fakeAudio(function (Request $request) {
            parse_str((string) parse_url($request->url(), PHP_URL_QUERY), $query);
            $page = (int) $query['page'];

            return Http::response([
                'audio_files' => array_map(
                    fn (int $n) => $this->verseFile(['verse_key' => "1:{$n}"]),
                    array_slice(range(1, 120), ($page - 1) * 50, 50)
                ),
                'pagination' => ['next_page' => $page < 3 ? $page + 1 : null],
            ]);
        });

        $keys = $this->getJson(self::CHAPTER_VERSES_URL)
            ->assertOk()
            ->assertJsonPath('data.chapter', 1)
            ->json('data.verses.*.verse_key');

        $this->assertSame(array_map(fn (int $n) => "1:{$n}", range(1, 120)), $keys);
    }

    public function test_reciter_ids_are_checked_against_their_own_catalog(): void
    {
        // 173 hanya ada di katalog audio surah.
        $this->fakeAudio(Http::response(['audio_file' => ['audio_url' => 'https://cdn.test/1.mp3']]));

        $this->getJson('/api/v1/quran/chapter-reciters/173/chapters/1')->assertOk();
        $this->getJson('/api/v1/quran/recitations/173/verses/1:1')
            ->assertNotFound()
            ->assertExactJson(['success' => false, 'message' => 'Qari tidak ditemukan.']);

        Http::assertNotSent(fn (Request $r) => str_contains($r->url(), 'recitations/173/by_ayah'));
    }

    public static function audioEndpoints(): array
    {
        return [
            'surah' => [self::CHAPTER_URL],
            'ayat' => [self::VERSE_URL],
            'ayat satu surah' => [self::CHAPTER_VERSES_URL],
        ];
    }

    #[DataProvider('audioEndpoints')]
    public function test_audio_missing_at_the_provider_returns_404(string $url): void
    {
        $this->fakeAudio(Http::response(['message' => 'upstream detail'], 404));

        $this->getJson($url)
            ->assertNotFound()
            ->assertExactJson(['success' => false, 'message' => 'Audio belum tersedia.']);
    }

    #[DataProvider('audioEndpoints')]
    public function test_empty_provider_response_returns_404(string $url): void
    {
        $this->fakeAudio(Http::response(['audio_files' => []]));

        $this->getJson($url)->assertNotFound()->assertJsonPath('message', 'Audio belum tersedia.');
    }

    #[DataProvider('audioEndpoints')]
    public function test_provider_failure_returns_502_and_is_not_cached(string $url): void
    {
        $this->fakeAudio(Http::sequence()
            ->push(['message' => 'upstream detail'], 503)
            ->push([
                'audio_file' => ['audio_url' => 'https://cdn.test/1.mp3'],
                'audio_files' => [$this->verseFile()],
            ]));

        $this->getJson($url)
            ->assertStatus(502)
            ->assertExactJson(['success' => false, 'message' => 'Gagal mengambil audio Quran.']);
        $this->getJson($url)->assertOk();
    }

    #[DataProvider('audioEndpoints')]
    public function test_provider_timeout_returns_502(string $url): void
    {
        Http::fake(fn () => throw new ConnectionException('timeout'));

        $this->getJson($url)->assertStatus(502)->assertJsonPath('success', false);
    }

    #[DataProvider('audioEndpoints')]
    public function test_audio_metadata_is_cached(string $url): void
    {
        $this->fakeAudio(Http::response([
            'audio_file' => ['audio_url' => 'https://cdn.test/1.mp3'],
            'audio_files' => [$this->verseFile()],
        ]));

        $first = $this->getJson($url)->assertOk()->json();
        $this->assertSame($first, $this->getJson($url)->assertOk()->json());

        Http::assertSentCount(3); // token + katalog + audio
    }

    public static function invalidRequests(): array
    {
        return [
            'surah 0' => ['chapter-reciters/7/chapters/0', 422],
            'surah 115' => ['chapter-reciters/7/chapters/115', 422],
            'ayat dari surah 115' => ['recitations/7/verses/115:1', 422],
            'ayat 0' => ['recitations/7/verses/1:0', 422],
            'daftar ayat surah 115' => ['recitations/7/chapters/115/verses', 422],
            'verse key bukan angka' => ['recitations/7/verses/abc', 404],
            'id bukan angka' => ['recitations/abc/verses/1:1', 404],
        ];
    }

    #[DataProvider('invalidRequests')]
    public function test_invalid_requests_never_reach_the_provider(string $path, int $status): void
    {
        Http::fake();

        $this->getJson("/api/v1/quran/{$path}")->assertStatus($status)->assertJsonPath('success', false);

        Http::assertNothingSent();
    }

    private const DOWNLOADS_URL = '/api/v1/quran/recitations/6/chapters/1/downloads';

    private function fakeSync(mixed $sync, mixed $snapshot = null): void
    {
        $this->fakeAudio(fn (Request $request) => str_contains($request->url(), '/resources/sync')
            ? $sync
            : $snapshot);
    }

    private function syncPage(array $mutations): mixed
    {
        return Http::response(['sync' => [
            'sync_until_sequence' => 10,
            'has_more' => false,
            'next_page_url' => null,
            'next_sync_token' => 'sync-token',
            'mutations' => $mutations,
        ]]);
    }

    private function published(): mixed
    {
        return $this->syncPage([[
            'type' => 'RESOURCE_CREATE',
            'resource_group' => 'recitations',
            'resource_id' => 6,
            'snapshot_url' => '/api/v4/resources/snapshots/recitations/6',
        ]]);
    }

    public function test_downloads_come_from_content_sync_and_are_cached(): void
    {
        $file = fn (string $key, string $url) => ['record_type' => 'audio_file', 'verse_key' => $key, 'url' => $url];
        $this->fakeSync($this->published(), Http::response(['records' => [
            $file('2:1', 'Husary/002001.mp3'),
            $file('1:10', 'Husary/001010.mp3'),
            $file('1:2', '//mirrors.quranicaudio.com/Husary/001002.mp3'),
            ['record_type' => 'chapter_audio_file', 'chapter_id' => 1, 'audio_url' => 'https://cdn.test/1.mp3'],
        ]]));

        $response = $this->getJson(self::DOWNLOADS_URL)
            ->assertOk()
            ->assertExactJson([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => [
                    'recitation_id' => 6,
                    'chapter' => 1,
                    'verses' => [
                        ['verse_key' => '1:2', 'audio_url' => 'https://mirrors.quranicaudio.com/Husary/001002.mp3'],
                        ['verse_key' => '1:10', 'audio_url' => 'https://verses.quran.foundation/Husary/001010.mp3'],
                    ],
                ],
            ]);
        $this->assertStringNotContainsString('sync-token', $response->getContent());

        $this->getJson('/api/v1/quran/recitations/6/chapters/2/downloads')
            ->assertOk()
            ->assertJsonCount(1, 'data.verses');
        Http::assertSentCount(3); // token + sync + snapshot
    }

    public function test_recitation_removed_from_content_sync_has_no_downloads(): void
    {
        $this->fakeSync($this->syncPage([]));

        $this->getJson(self::DOWNLOADS_URL)->assertOk()->assertJsonPath('data.verses', []);
    }

    public function test_downloads_can_be_withdrawn(): void
    {
        config(['services.quran_foundation.audio_downloads' => false]);
        Http::fake();

        $this->getJson(self::DOWNLOADS_URL)->assertOk()->assertJsonPath('data.verses', []);
        Http::assertNothingSent();
    }

    /**
     * Daftar kosong menghapus unduhan pengguna, jadi gangguan tidak boleh
     * terbaca sebagai daftar kosong.
     */
    public function test_sync_trouble_is_never_an_empty_list(): void
    {
        $responses = [
            [Http::response([], 503), null],
            [Http::response(['unexpected' => true]), null],
            [$this->published(), Http::response([], 404)],
            [$this->published(), Http::response(['unexpected' => true])],
        ];

        foreach ($responses as [$sync, $snapshot]) {
            Http::swap(new \Illuminate\Http\Client\Factory);
            $this->fakeSync($sync, $snapshot);
            $this->getJson(self::DOWNLOADS_URL)->assertStatus(502)->assertJsonPath('success', false);
        }
    }

    public function test_downloads_reject_an_invalid_chapter(): void
    {
        Http::fake();

        $this->getJson('/api/v1/quran/recitations/6/chapters/115/downloads')->assertStatus(422);
        Http::assertNothingSent();
    }
}
