<?php

namespace Tests\Feature\Quran;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class QuranApiTest extends TestCase
{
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

    /**
     * Provider tiruan: menerapkan default 10 dan maksimum 50 ayat per request.
     */
    private function fakeProvider(int $totalVerses): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token', 'expires_in' => 3600]),
            'api.test/*' => function (Request $request) use ($totalVerses) {
                parse_str((string) parse_url($request->url(), PHP_URL_QUERY), $query);
                $perPage = min(50, (int) ($query['per_page'] ?? 10));
                $page = (int) ($query['page'] ?? 1);
                $numbers = array_slice(range(1, $totalVerses), ($page - 1) * $perPage, $perPage);

                return Http::response([
                    'verses' => array_map(fn (int $n) => ['id' => $n], $numbers),
                    'pagination' => [
                        'per_page' => $perPage,
                        'current_page' => $page,
                        'next_page' => $page * $perPage < $totalVerses ? $page + 1 : null,
                        'total_pages' => (int) ceil($totalVerses / $perPage),
                        'total_records' => $totalVerses,
                    ],
                ]);
            },
        ]);
    }

    private function fakeFailure(int $status): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token', 'expires_in' => 3600]),
            'api.test/*' => Http::response(['error' => 'upstream detail'], $status),
        ]);
    }

    public static function pageEndpoints(): array
    {
        return [
            'pages' => ['/api/v1/quran/pages/604'],
            'verses/by-page' => ['/api/v1/quran/verses/by-page/604'],
        ];
    }

    #[DataProvider('pageEndpoints')]
    public function test_mushaf_page_returns_more_than_ten_verses(string $url): void
    {
        $this->fakeProvider(15);

        $this->getJson($url)
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonCount(15, 'data.verses')
            ->assertJsonPath('data.pagination.next_page', null)
            ->assertJsonPath('data.pagination.total_records', 15);
    }

    #[DataProvider('pageEndpoints')]
    public function test_mushaf_page_follows_provider_pagination(string $url): void
    {
        $this->fakeProvider(60);

        $this->getJson($url)
            ->assertOk()
            ->assertJsonCount(60, 'data.verses')
            ->assertJsonPath('data.verses.59.id', 60)
            ->assertJsonPath('data.pagination.total_pages', 1);
    }

    public static function cachedEndpoints(): array
    {
        return [
            'by-chapter' => ['/api/v1/quran/verses/by-chapter/1'],
            'by-key' => ['/api/v1/quran/verses/by-key/1:1'],
            'by-page' => ['/api/v1/quran/verses/by-page/1'],
            'navigation' => ['/api/v1/quran/navigation/juzs/1/verses'],
            'resources' => ['/api/v1/quran/resources/tafsirs'],
        ];
    }

    #[DataProvider('cachedEndpoints')]
    public function test_cache_is_not_shared_between_environments(string $url): void
    {
        $this->fakeProvider(3);

        $this->getJson($url)->assertOk();
        $this->getJson($url)->assertOk();
        Http::assertSentCount(2); // token + satu request, sisanya dari cache

        config([
            'services.quran_foundation.environment' => 'production',
            'services.quran_foundation.auth_base_url' => 'https://auth.test/production',
            'services.quran_foundation.api_base_url' => 'https://api.test/production',
        ]);

        $this->getJson($url)->assertOk();

        Http::assertSentCount(4);
        Http::assertSent(fn (Request $r) => str_starts_with($r->url(), 'https://auth.test/production'));
        Http::assertSent(fn (Request $r) => str_starts_with($r->url(), 'https://api.test/production'));
    }

    public static function verseEndpoints(): array
    {
        return [
            'by-chapter' => ['/api/v1/quran/verses/by-chapter/1'],
            'by-key' => ['/api/v1/quran/verses/by-key/1:1'],
            'by-page' => ['/api/v1/quran/verses/by-page/1'],
        ];
    }

    #[DataProvider('verseEndpoints')]
    public function test_provider_failure_returns_502(string $url): void
    {
        $this->fakeFailure(503);

        $this->getJson($url)
            ->assertStatus(502)
            ->assertExactJson([
                'success' => false,
                'message' => 'Gagal mengambil data ayat.',
            ]);
    }

    #[DataProvider('verseEndpoints')]
    public function test_provider_timeout_returns_502(string $url): void
    {
        Http::fake(fn () => throw new ConnectionException('timeout'));

        $this->getJson($url)
            ->assertStatus(502)
            ->assertJsonPath('success', false);
    }

    public function test_failure_is_not_cached(): void
    {
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token']),
            'api.test/*' => Http::sequence()
                ->push([], 503)
                ->push(['verse' => ['id' => 1]]),
        ]);

        $this->getJson('/api/v1/quran/verses/by-key/1:1')->assertStatus(502);
        $this->getJson('/api/v1/quran/verses/by-key/1:1')
            ->assertOk()
            ->assertJsonPath('data.verse.id', 1);
    }

    public function test_unknown_verse_returns_404(): void
    {
        $this->fakeFailure(404);

        $this->getJson('/api/v1/quran/verses/by-key/1:300')
            ->assertNotFound()
            ->assertExactJson([
                'success' => false,
                'message' => 'Ayat tidak ditemukan.',
            ]);
    }

    public static function locallyPaginatedTypes(): array
    {
        return [
            'rub' => ['rub-el-hizbs', 'verses/by_rub_el_hizb/1'],
            'ruku' => ['rukus', 'verses/by_ruku/1'],
        ];
    }

    #[DataProvider('locallyPaginatedTypes')]
    public function test_rub_and_ruku_honour_pagination_the_provider_ignores(string $type, string $endpoint): void
    {
        // Perilaku nyata PRELIVE: page dan per_page diabaikan.
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token']),
            'api.test/*' => Http::response([
                'verses' => array_map(fn (int $n) => ['id' => $n], range(1, 12)),
                'pagination' => ['per_page' => 12, 'current_page' => 1, 'next_page' => null, 'total_pages' => 1, 'total_records' => 12],
            ]),
        ]);
        $url = "/api/v1/quran/navigation/{$type}/1/verses?per_page=5";

        $this->getJson("{$url}&page=1")->assertOk()
            ->assertJsonPath('data.verses.*.id', [1, 2, 3, 4, 5])
            ->assertJsonPath('data.pagination.next_page', 2);
        $this->getJson("{$url}&page=3")->assertOk()
            ->assertJsonPath('data.verses.*.id', [11, 12])
            ->assertJsonPath('data.pagination.next_page', null)
            ->assertJsonPath('data.pagination.total_records', 12)
            ->assertJsonPath('meta.page', 3);
        $this->getJson("{$url}&page=4")->assertOk()->assertJsonCount(0, 'data.verses');

        Http::assertSentCount(2); // token + satu request; semua halaman dari cache
        Http::assertSent(fn (Request $r) => str_contains($r->url(), $endpoint . '?'));
    }

    public static function cachedOnceEndpoints(): array
    {
        return [
            'pages' => ['/api/v1/quran/pages/3'],
            'chapters' => ['/api/v1/quran/chapters'],
        ];
    }

    #[DataProvider('cachedOnceEndpoints')]
    public function test_pages_and_chapters_are_cached(string $url): void
    {
        $this->fakeProvider(11);

        $first = $this->getJson($url)->assertOk()->json();
        $this->assertSame($first, $this->getJson($url)->assertOk()->json());

        Http::assertSentCount(2);
    }

    public function test_page_gives_the_font_of_that_page(): void
    {
        $this->fakeProvider(3);

        $this->getJson('/api/v1/quran/pages/604')
            ->assertOk()
            ->assertJsonPath('mushaf.page', 604)
            ->assertJsonPath('mushaf.font', [
                'format' => 'ttf',
                'url' => 'https://verses.quran.foundation/fonts/quran/hafs/v2/ttf/p604.ttf',
                'attribution' => 'Quran fonts provided by Quran Foundation.',
            ]);
    }

    public function test_chapter_meanings_follow_the_language(): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token', 'expires_in' => 3600]),
            'api.test/*language=id*' => Http::response(['chapters' => [
                ['id' => 62, 'translated_name' => ['language_name' => 'indonesian', 'name' => "Hari Jum\\'at"]],
            ]]),
            'api.test/*language=ar*' => Http::response(['chapters' => [
                ['id' => 62, 'translated_name' => ['language_name' => 'arabic', 'name' => 'سورة الجمعة']],
            ]]),
        ]);

        $this->getJson('/api/v1/quran/chapters')
            ->assertOk()
            ->assertJsonPath('data.chapters.0.translated_name.language_name', 'indonesian')
            ->assertJsonPath('data.chapters.0.translated_name.name', "Hari Jum'at");
        $this->getJson('/api/v1/quran/chapters?language=ar')
            ->assertOk()
            ->assertJsonPath('data.chapters.0.translated_name.name', 'سورة الجمعة');
        $this->getJson('/api/v1/quran/chapters?language=fr')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('language');
    }

    public function test_navigation_accepts_textual_booleans(): void
    {
        $this->fakeProvider(3);
        $url = '/api/v1/quran/navigation/juzs/1/verses?words=';

        $this->getJson($url . 'true')->assertOk()->assertJsonPath('meta.words_included', true);
        $this->getJson($url . 'false')->assertOk()->assertJsonPath('meta.words_included', false);
        $this->getJson($url . 'abc')->assertUnprocessable()->assertJsonValidationErrors('words');
    }

    public static function malformedUrls(): array
    {
        return [
            'nomor bukan angka' => ['navigation/juzs/abc/verses'],
            'nomor navigasi terlalu besar' => ['navigation/juzs/99999999999999999999/verses'],
            'nomor halaman terlalu besar' => ['pages/99999999999999999999'],
            'rute tidak ada' => ['tidak-ada'],
        ];
    }

    #[DataProvider('malformedUrls')]
    public function test_malformed_urls_return_404(string $path): void
    {
        $this->getJson("/api/v1/quran/{$path}")
            ->assertNotFound()
            ->assertExactJson(['success' => false, 'message' => 'Data tidak ditemukan.']);
    }

    public function test_validation_errors_use_the_api_envelope(): void
    {
        $this->getJson('/api/v1/quran/resources/tafsirs?language=xx')
            ->assertUnprocessable()
            ->assertJsonPath('success', false)
            ->assertJsonStructure(['success', 'message', 'errors' => ['language']]);
    }

    public function test_requests_are_rate_limited_per_ip(): void
    {
        config(['services.quran_foundation.rate_limit' => 2]);
        $url = '/api/v1/quran/navigation/juzs';

        $this->getJson($url)->assertOk();
        $this->getJson($url)->assertOk();
        $this->getJson($url)
            ->assertTooManyRequests()
            ->assertHeader('Retry-After')
            ->assertJsonPath('success', false);

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.9'])->getJson($url)->assertOk();
        $this->getJson('/api/v1/health')->assertOk();
    }

    public function test_token_is_refreshed_before_the_provider_expiry(): void
    {
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token', 'expires_in' => 600]),
            'api.test/*' => Http::response(['verses' => []]),
        ]);
        $tokenRequests = fn () => Http::recorded(
            fn (Request $r) => str_starts_with($r->url(), 'https://auth.test')
        )->count();

        $this->getJson('/api/v1/quran/navigation/juzs/1/verses')->assertOk();
        $this->travel(8)->minutes();
        $this->getJson('/api/v1/quran/navigation/juzs/2/verses')->assertOk();
        $this->assertSame(1, $tokenRequests());

        $this->travel(2)->minutes();
        $this->getJson('/api/v1/quran/navigation/juzs/3/verses')->assertOk();
        $this->assertSame(2, $tokenRequests());
    }

    public function test_invalid_translation_ids_still_return_422(): void
    {
        Http::preventStrayRequests();

        $this->getJson('/api/v1/quran/verses/by-key/1:1?translations=abc')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('translations');
    }
}
