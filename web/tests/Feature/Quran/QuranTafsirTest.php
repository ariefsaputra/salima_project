<?php

namespace Tests\Feature\Quran;

use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class QuranTafsirTest extends TestCase
{
    private const IBN_KATHIR = '/api/v1/quran/tafsirs/ibnu-katsir-en/verses/2:154';

    private const MUKHTASHAR = '/api/v1/quran/tafsirs/mukhtashar-id/verses/2:153';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.quran_foundation.environment' => 'prelive',
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
            'tafsir.quranenc_base_url' => 'https://enc.test',
        ]);
    }

    private function fakeProviders(mixed $foundation = null, mixed $chapter = null): void
    {
        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            'api.test/*' => $foundation,
            'enc.test/api/v1/translation/sura/*' => $chapter,
        ]);
    }

    private function foundationTafsir(array $override = []): array
    {
        return ['tafsir' => array_merge([
            'verses' => ['2:153' => ['id' => 160], '2:154' => ['id' => 161]],
            'resource_id' => 169,
            'slug' => 'en-tafisr-ibn-kathir',
            'text' => '<h2>The Virtue of Patience and Prayer</h2><p>After Allah commanded</p>',
        ], $override)];
    }

    public function test_index_lists_kitabs_with_their_source(): void
    {
        Http::preventStrayRequests();

        $this->getJson('/api/v1/quran/tafsirs')
            ->assertOk()
            ->assertJsonCount(6, 'data.tafsirs')
            ->assertJsonPath('data.tafsirs.0', [
                'id' => 'mukhtashar-id',
                'name' => 'Al-Mukhtashar',
                'author' => 'Markaz Tafsir Riyadh',
                'language' => 'id',
                'source' => ['name' => 'QuranEnc.com', 'url' => 'https://quranenc.com'],
            ]);
    }

    public function test_foundation_tafsir_reports_the_verses_it_covers(): void
    {
        $this->fakeProviders(Http::response($this->foundationTafsir()));

        foreach (range(1, 2) as $_) {
            $this->getJson(self::IBN_KATHIR)
                ->assertOk()
                ->assertJsonPath('data.kitab.id', 'ibnu-katsir-en')
                ->assertJsonPath('data.verse_key', '2:154')
                ->assertJsonPath('data.covers', ['from' => 153, 'to' => 154])
                ->assertJsonPath('data.blocks', [
                    ['type' => 'heading', 'level' => 2, 'text' => 'The Virtue of Patience and Prayer'],
                    ['type' => 'paragraph', 'text' => 'After Allah commanded'],
                ])
                ->assertDontSee('secret-token');
        }

        // Token dan tafsir masing-masing sekali: jawaban kedua dari cache.
        Http::assertSentCount(2);
        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/tafsirs/169/by_ayah/2:154'));
    }

    public function test_quranenc_text_is_not_changed(): void
    {
        $text = "Wahai orang-orang beriman!Mintalah <pertolongan> & sabar.[1]\nParagraf kedua.";
        $this->fakeProviders(chapter: Http::response(['result' => [
            ['sura' => '2', 'aya' => '152', 'translation' => 'Ayat lain', 'footnotes' => null],
            ['sura' => '2', 'aya' => '153', 'translation' => $text, 'footnotes' => '[1] Catatan.'],
        ]]));

        $this->getJson(self::MUKHTASHAR)
            ->assertOk()
            ->assertJsonPath('data.version', '1.0.0')
            ->assertJsonPath('data.covers', ['from' => 153, 'to' => 153])
            ->assertJsonPath('data.blocks.0.text', 'Wahai orang-orang beriman!Mintalah <pertolongan> & sabar.[1]')
            ->assertJsonPath('data.blocks.1.text', 'Paragraf kedua.')
            ->assertJsonPath('data.footnotes', '[1] Catatan.');

        Http::assertSent(fn (Request $r) => $r->url() === 'https://enc.test/api/v1/translation/sura/indonesian_mokhtasar/2');
    }

    public function test_missing_tafsir_returns_404(): void
    {
        $this->fakeProviders(
            Http::response(['status' => 404, 'error' => 'Tafsir not found for ayah'], 404),
            Http::response(['result' => [['aya' => '153', 'translation' => ' ']]])
        );

        foreach ([self::IBN_KATHIR, self::MUKHTASHAR] as $url) {
            $this->getJson($url)->assertNotFound()->assertExactJson([
                'success' => false,
                'message' => 'Tafsir ayat ini belum tersedia di kitab ini.',
            ]);
        }
    }

    public function test_provider_failures_return_502_and_are_not_cached(): void
    {
        $this->fakeProviders(
            Http::sequence()->push([], 500)->push($this->foundationTafsir()),
            Http::sequence()->push(['result' => []])->push(['result' => [['aya' => '153', 'translation' => 'Isi']]])
        );

        foreach ([self::IBN_KATHIR, self::MUKHTASHAR] as $url) {
            $this->getJson($url)->assertStatus(502)->assertExactJson([
                'success' => false,
                'message' => 'Gagal mengambil tafsir.',
            ]);
            $this->getJson($url)->assertOk();
        }
    }

    public function test_another_kitab_is_never_served_under_this_name(): void
    {
        $this->fakeProviders(Http::response($this->foundationTafsir(['slug' => 'en-other'])));

        $this->getJson(self::IBN_KATHIR)->assertStatus(502);
    }

    #[DataProvider('invalidRequests')]
    public function test_invalid_requests_never_reach_a_provider(string $path, int $status): void
    {
        Http::preventStrayRequests();
        Http::fake();

        $this->getJson("/api/v1/quran/tafsirs/{$path}")
            ->assertStatus($status)
            ->assertJsonPath('success', false);

        Http::assertNothingSent();
    }

    public static function invalidRequests(): array
    {
        return [
            'kitab tidak dikenal' => ['tidak-ada/verses/2:153', 404],
            'surah di luar mushaf' => ['mukhtashar-id/verses/115:1', 422],
            'ayat di luar surah' => ['mukhtashar-id/verses/1:8', 422],
        ];
    }
}
