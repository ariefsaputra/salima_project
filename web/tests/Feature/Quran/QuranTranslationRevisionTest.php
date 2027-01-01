<?php

namespace Tests\Feature\Quran;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class QuranTranslationRevisionTest extends TestCase
{
    use RefreshDatabase;

    private const ORIGINAL = 'Dan orang-orang yang sabar karena mencari keridaan Tuhan-nya';

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
            'services.quran_foundation.search_translations' => [134, 33],
        ]);

        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token', 'expires_in' => 3600]),
            'api.test/*' => fn (Request $request) => Http::response(match (true) {
                str_contains($request->url(), '/resources/translations') => [
                    'translations' => [['id' => 134], ['id' => 33]],
                ],
                str_contains($request->url(), '/chapters') => ['chapters' => [[
                    'id' => 13, 'name_simple' => 'Ar-Ra\'d', 'name_arabic' => 'الرعد', 'verses_count' => 2,
                ]]],
                str_contains($request->url(), '/by_key/18:28') => ['verse' => $this->verse(18, 28)],
                str_contains($request->url(), '/by_key/') => ['verse' => $this->verse(13, 22)],
                default => ['verses' => [$this->verse(13, 21), $this->verse(13, 22)]],
            }),
        ]);
    }

    private function verse(int $chapter, int $number): array
    {
        return [
            'id' => $number,
            'verse_key' => "{$chapter}:{$number}",
            'verse_number' => $number,
            'text_imlaei_simple' => 'وجه',
            'text_uthmani_simple' => 'وجه',
            'text_qpc_hafs' => 'وجه',
            'translations' => [
                ['resource_id' => 134, 'text' => self::ORIGINAL],
                ['resource_id' => 33, 'text' => 'Kemenag'],
            ],
        ];
    }

    public function test_replacement_is_sent_with_its_source_beside_the_original(): void
    {
        foreach (['by-key/13:22' => 'data.verse', 'by-chapter/13' => 'data.verses.1', 'by-page/252' => 'data.verses.1'] as $path => $at) {
            $response = $this->getJson("/api/v1/quran/verses/{$path}?translations=134,33")
                ->assertOk()
                ->assertJsonPath("{$at}.translations.0.text", self::ORIGINAL)
                ->assertJsonPath("{$at}.translations.0.revision.adapted", true)
                ->assertJsonPath("{$at}.translations.0.revision.source.publisher", 'QuranEnc.com')
                ->assertJsonPath("{$at}.translations.0.revision.note", null)
                ->assertJsonMissingPath("{$at}.translations.1.revision");

            $this->assertStringContainsString(
                'mencari Wajah Rabbnya, mendirikan shalat',
                $response->json("{$at}.translations.0.revision.text")
            );
        }

        $this->getJson('/api/v1/quran/verses/by-chapter/13?translations=134')
            ->assertJsonMissingPath('data.verses.0.translations.0.revision');
    }

    public function test_verse_without_a_replacement_gets_only_a_note(): void
    {
        $this->getJson('/api/v1/quran/verses/by-key/18:28?translations=134')
            ->assertJsonPath('data.verse.translations.0.revision.text', null)
            ->assertJsonPath('data.verse.translations.0.revision.source', null)
            ->assertJsonPath(
                'data.verse.translations.0.revision.note',
                'Catatan Salima: lafaz Arabnya "wajhahu", artinya "wajah-Nya".'
            );
    }

    public function test_search_finds_both_texts_and_returns_the_replacement(): void
    {
        $this->artisan('quran:search-sync')->assertSuccessful();

        foreach (['mencari wajah rabbnya', '13:22'] as $query) {
            $this->getJson('/api/v1/quran/search?' . http_build_query(['q' => $query]))
                ->assertJsonCount(1, 'data.verses')
                ->assertJsonPath('data.verses.0.verse_key', '13:22')
                ->assertJsonPath('data.verses.0.translation.text', self::ORIGINAL)
                ->assertJsonPath('data.verses.0.translation.revision.adapted', true);
        }

        $this->getJson('/api/v1/quran/search?q=keridaan')
            ->assertJsonCount(2, 'data.verses')
            ->assertJsonMissingPath('data.verses.0.translation.revision');
    }

    public function test_index_built_before_the_replacement_is_outdated(): void
    {
        $this->artisan('quran:search-sync')->assertSuccessful();
        $this->artisan('quran:search-sync --if-outdated')
            ->expectsOutputToContain('sudah sesuai konfigurasi');

        DB::table('quran_search_translations')->where(['resource_id' => 134, 'verse_id' => 22])
            ->update(['search_text' => ' mencari keridaan ']);

        $this->artisan('quran:search-sync --if-outdated')
            ->doesntExpectOutputToContain('sudah sesuai konfigurasi');
        $this->getJson('/api/v1/quran/search?q=wajah')->assertJsonCount(1, 'data.verses');
    }

    /**
     * Teks As-Sa'di hanya boleh berbeda pada tanda hubung sisa cetakan dan
     * penjelasan sifat di dalam kurung.
     */
    public function test_adapted_texts_keep_every_other_letter_of_the_original(): void
    {
        $this->assertCount(11, config('quran_translation.replacements'));

        foreach (config('quran_translation.replacements') as $key => $item) {
            $this->assertStringNotContainsString('(pengawasan)', $item['text'], $key);

            if (isset($item['original'])) {
                $plain = fn (string $text) => str_replace(['-', ' ', '(pengawasan)'], '', $text);
                $this->assertSame($plain($item['original']), $plain($item['text']), $key);
            }
        }
    }
}
