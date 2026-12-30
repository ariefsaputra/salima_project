<?php

namespace Tests\Feature\Quran;

use App\Services\Quran\Search\SearchTextNormalizer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

/**
 * Bentuk respons tiruan mengikuti PRELIVE (29 Desember 2026).
 */
class QuranSearchTest extends TestCase
{
    use RefreshDatabase;

    private const URL = '/api/v1/quran/search';

    private bool $failChapterTwo = false;

    private array $catalog = [134, 33, 39, 85];

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
        ]);

        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'secret-token', 'expires_in' => 3600]),
            'api.test/*' => fn (Request $request) => match (true) {
                str_contains($request->url(), '/resources/translations') => Http::response([
                    'translations' => array_map(fn (int $id) => ['id' => $id], $this->catalog),
                ]),
                str_contains($request->url(), '/chapters') => Http::response(['chapters' => [
                    $this->chapter(1, 'Al-Fatihah', 'الفاتحة', 'Pembukaan', 3),
                    $this->chapter(36, 'Ya-Sin', 'يس', 'Yasin', 1),
                ]]),
                str_contains($request->url(), '/by_chapter/1?') => Http::response(['verses' => [
                    $this->verse(1, 1, 'بسم الله الرحمن الرحيم', 'بسم الله الرحمن الرحيم', 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.'),
                    $this->verse(2, 2, 'الحمد لله رب العالمين', 'الحمد لله رب العلمين', 'Segala puji bagi Allah, Tuhan seluruh alam,'),
                    $this->verse(4, 4, 'مالك يوم الدين', 'ملك يوم الدين', 'Pemilik hari pembalasan.<sup foot_note=134952>1</sup> Al-Qur\'an &amp; hari-hari'),
                ]]),
                $this->failChapterTwo => Http::response([], 500),
                default => Http::response(['verses' => [
                    $this->verse(3706, 1, 'يس', 'يس', 'Ya Sin. Pengasih Maha'),
                ]]),
            },
        ]);
    }

    private function chapter(int $id, string $name, string $arabic, string $translated, int $verses): array
    {
        return [
            'id' => $id,
            'name_simple' => $name,
            'name_arabic' => $arabic,
            'translated_name' => ['language_name' => 'indonesian', 'name' => $translated],
            'revelation_place' => 'makkah',
            'verses_count' => $verses,
        ];
    }

    private function verse(int $id, int $number, string $imlaei, string $uthmani, string $translation): array
    {
        return [
            'id' => $id,
            'verse_number' => $number,
            'page_number' => 99,
            'words' => [['id' => $id * 10, 'v2_page' => 1]],
            'text_imlaei_simple' => $imlaei,
            'text_uthmani_simple' => $uthmani,
            'text_qpc_hafs' => $id === 4 ? 'ملك أصلي ٤' : "asli {$id}",
            'translations' => [
                ['id' => $id, 'resource_id' => 134, 'text' => $translation],
                ['id' => $id + 3000, 'resource_id' => 33, 'text' => "Kemenag {$id}"],
                ['id' => $id + 6000, 'resource_id' => 39, 'text' => "Melayu {$id}"],
                ['id' => $id + 9000, 'resource_id' => 85, 'text' => "English {$id}"],
            ],
        ];
    }

    private function sync(): void
    {
        $this->artisan('quran:search-sync')->assertSuccessful();
    }

    private function keys(array $params): array
    {
        return $this->getJson(self::URL . '?' . http_build_query($params))
            ->assertOk()
            ->json('data.verses.*.verse_key');
    }

    public function test_result_shape(): void
    {
        $this->sync();

        $this->getJson(self::URL . '?q=pembalasan')
            ->assertOk()
            ->assertExactJson([
                'success' => true,
                'provider' => 'quran_foundation',
                'data' => [
                    'query' => 'pembalasan',
                    'match_type' => 'translation',
                    'chapters' => [],
                    'verses' => [[
                        'verse_key' => '1:4',
                        'chapter_id' => 1,
                        'verse_number' => 4,
                        'page_number' => 1,
                        'text_qpc_hafs' => 'ملك أصلي ٤',
                        'translation' => ['resource_id' => 134, 'text' => "Pemilik hari pembalasan. Al-Qur'an & hari-hari"],
                    ]],
                    'pagination' => [
                        'per_page' => 20, 'current_page' => 1, 'next_page' => null,
                        'total_pages' => 1, 'total_records' => 1,
                    ],
                    'index' => [
                        'sync_status' => 'partial', 'chapters_count' => 114,
                        'synced_chapters_count' => 2, 'synced_verses_count' => 4,
                    ],
                ],
            ]);
    }

    public static function queries(): array
    {
        return [
            'case and punctuation' => ['PUJI, bagi', ['1:2']],
            'apostrophe is ignored' => ['quran', ['1:4']],
            'all words required' => ['puji pembalasan', []],
            'exact phrase ranks first' => ['pengasih maha', ['1:1', '36:1']],
            'scattered words rank last' => ['maha pengasih', ['1:1', '36:1']],
            'phrase beats verse order' => ['sin pengasih', ['36:1']],
            'arabic typed plainly' => ['العالمين', ['1:2']],
            'arabic copied from the mushaf' => ['ٱلۡعَٰلَمِينَ', ['1:2']],
            'arabic with harakat' => ['ٱلرَّحْمَـٰنِ', ['1:1']],
            'arabic copied with its verse number' => ['ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ ٢', ['1:2']],
            'spelling found only in the displayed text' => ['مٰلك أصلي ٤', ['1:4']],
            'verse key' => ['1:2', ['1:2']],
            'unknown verse key' => ['1:300', []],
        ];
    }

    #[DataProvider('queries')]
    public function test_matching(string $query, array $expected): void
    {
        $this->sync();

        $this->assertSame($expected, $this->keys(['q' => $query]));
    }

    public function test_whole_word_ranks_before_partial_word(): void
    {
        $this->sync();
        DB::table('quran_search_translations')->where(['resource_id' => 134, 'verse_id' => 1])
            ->update(['search_text' => ' harian ']);

        $this->assertSame(['1:4', '1:1'], $this->keys(['q' => 'hari']));
    }

    public function test_chapter_names_are_matched(): void
    {
        $this->sync();

        foreach (['yasin', 'Surah Ya-Sin', 'سورة يس يس'] as $i => $query) {
            $ids = $this->getJson(self::URL . '?' . http_build_query(['q' => $query]))->json('data.chapters.*.id');
            $this->assertSame($i < 2 ? [36] : [], $ids, $query);
        }

        $this->getJson(self::URL . '?q=pembukaan')->assertJsonPath('data.chapters.0.name_simple', 'Al-Fatihah');
        $this->getJson(self::URL . '?' . http_build_query(['q' => 'الفاتحه']))->assertJsonPath('data.chapters.0.id', 1);
    }

    public function test_filters_and_pagination(): void
    {
        $this->sync();

        $this->assertSame(['36:1'], $this->keys(['q' => 'pengasih', 'chapter' => 36]));
        $this->assertSame(['1:2'], $this->keys(['q' => 'english 2', 'translation' => 85]));
        $this->assertSame(['1:2'], $this->keys(['q' => 'kemenag 2', 'translation' => 33]));

        $this->getJson(self::URL . '?q=english&translation=85&per_page=3&page=1')
            ->assertJsonCount(3, 'data.verses')
            ->assertJsonPath('data.pagination.next_page', 2)
            ->assertJsonPath('data.pagination.total_records', 4);
        $this->assertSame(['36:1'], $this->keys(['q' => 'english', 'translation' => 85, 'per_page' => 3, 'page' => 2]));
    }

    public function test_invalid_requests(): void
    {
        $this->sync();

        foreach (['', '?q=a', '?q=%25%25%25', '?q[]=ab', '?q=ab&chapter=115', '?q=ab&per_page=51', '?q=ab&translation=57'] as $query) {
            $this->getJson(self::URL . $query)->assertStatus(422)->assertJsonPath('success', false);
        }
    }

    public function test_empty_index_is_reported(): void
    {
        $this->getJson(self::URL . '?q=allah')
            ->assertStatus(503)
            ->assertExactJson(['success' => false, 'message' => 'Indeks pencarian belum tersedia.']);
    }

    public function test_partial_index_is_never_reported_as_complete(): void
    {
        $this->artisan('quran:search-sync')
            ->expectsOutputToContain('Indeks PARSIAL: 2 dari 114 surah')
            ->doesntExpectOutputToContain('Indeks lengkap')
            ->assertSuccessful();
    }

    public function test_failed_sync_keeps_the_previous_index(): void
    {
        $this->sync();
        $this->failChapterTwo = true;

        $this->artisan('quran:search-sync')->assertFailed();

        $this->assertSame(['1:2'], $this->keys(['q' => 'puji']));
        $this->assertSame(4, DB::table('quran_search_verses')->count());
    }

    public function test_sync_can_be_repeated(): void
    {
        $this->sync();
        $this->sync();

        $this->assertSame(4, DB::table('quran_search_verses')->count());
    }

    public function test_sync_rejects_translations_missing_from_the_catalog(): void
    {
        $this->catalog = [134, 33];

        $this->artisan('quran:search-sync')
            ->expectsOutputToContain('Terjemahan tidak ada di katalog provider: 39, 85')
            ->assertFailed();
    }

    public function test_sync_if_outdated_follows_the_configured_translations(): void
    {
        config(['services.quran_foundation.search_translations' => [33, 39, 85]]);
        $this->sync();
        DB::table('quran_search_translations')->where('resource_id', 134)->delete();

        $this->artisan('quran:search-sync --if-outdated')
            ->expectsOutputToContain('sudah sesuai konfigurasi')
            ->assertSuccessful();
        $this->getJson(self::URL . '?q=puji&translation=134')->assertStatus(422);

        config(['services.quran_foundation.search_translations' => [134, 33, 39, 85]]);
        $this->artisan('quran:search-sync --if-outdated')->assertSuccessful();
        $this->assertSame(['1:2'], $this->keys(['q' => 'puji']));
    }

    /**
     * Teks asli 1:2 dari terjemahan 134, dengan tag catatan kaki yang rusak.
     */
    public function test_damaged_footnotes_leave_only_the_translation(): void
    {
        $this->assertSame(
            'Segala puji bagi Allah, Tuhan semesta alam.',
            (new SearchTextNormalizer)->plainText(
                'Segala puji<sup foot_note=682<sup foot_note=209772>2</sup>2>1</sup> bagi Allah, Tuhan3 semesta alam.'
            )
        );
    }
}
