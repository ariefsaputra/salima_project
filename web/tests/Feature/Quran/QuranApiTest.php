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

    public function test_invalid_translation_ids_still_return_422(): void
    {
        Http::preventStrayRequests();

        $this->getJson('/api/v1/quran/verses/by-key/1:1?translations=abc')
            ->assertUnprocessable()
            ->assertJsonValidationErrors('translations');
    }
}
