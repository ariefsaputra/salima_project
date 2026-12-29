<?php

namespace Tests\Feature\Me;

use App\Models\User;
use App\Services\Quran\VerseKey;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class QuranReadingTest extends TestCase
{
    use RefreshDatabase;

    private const BOOKMARKS = '/api/v1/me/quran/bookmarks';

    private const LAST_READ = '/api/v1/me/quran/last-read';

    protected function setUp(): void
    {
        parent::setUp();

        $this->travelTo('2026-12-29T10:00:00Z');
    }

    public function test_guest_token_opens_private_data(): void
    {
        $response = $this->postJson('/api/v1/auth/guest')
            ->assertCreated()
            ->assertJsonPath('data.token_type', 'Bearer')
            ->assertJsonPath('data.user.is_guest', true);

        // Tamu kedua membuktikan email kosong tidak bentrok.
        $this->postJson('/api/v1/auth/guest')->assertCreated();

        $this->withToken($response->json('data.token'))
            ->putJson(self::BOOKMARKS.'/2:255')
            ->assertOk()
            ->assertExactJson(['success' => true, 'data' => [
                'verse_key' => '2:255',
                'is_bookmarked' => true,
                'updated_at' => '2026-12-29T10:00:00.000Z',
            ]]);
        $this->assertDatabaseHas('quran_bookmarks', ['user_id' => $response->json('data.user.id'), 'verse_number' => 255]);
    }

    public function test_requests_without_a_valid_token_get_401_json(): void
    {
        config(['app.debug' => false]);

        // Tanpa header Accept, seperti dibuka dari browser.
        $this->get(self::BOOKMARKS)->assertUnauthorized()->assertJsonPath('success', false);
        $this->withToken('1|salah')->get(self::LAST_READ)->assertUnauthorized()->assertJsonPath('success', false);
    }

    public function test_bookmarks_are_listed_newest_first_and_kept_per_user(): void
    {
        $this->signIn();
        $this->putJson(self::BOOKMARKS.'/114:6', ['updated_at' => '2026-12-29T08:00:00Z'])->assertOk();

        $this->signIn();
        $this->getJson(self::BOOKMARKS)->assertExactJson(['success' => true, 'count' => 0, 'data' => []]);
        $this->putJson(self::BOOKMARKS.'/1:1', ['updated_at' => '2026-12-29T08:00:00Z'])->assertOk();
        // 15:30 WIB = 08:30 UTC.
        $this->putJson(self::BOOKMARKS.'/18:10', ['updated_at' => '2026-12-29T15:30:00.123456+07:00'])->assertOk();

        $this->getJson(self::BOOKMARKS)->assertExactJson(['success' => true, 'count' => 2, 'data' => [
            ['verse_key' => '18:10', 'chapter_id' => 18, 'verse_number' => 10, 'updated_at' => '2026-12-29T08:30:00.123Z'],
            ['verse_key' => '1:1', 'chapter_id' => 1, 'verse_number' => 1, 'updated_at' => '2026-12-29T08:00:00.000Z'],
        ]]);
    }

    public function test_the_newest_bookmark_change_wins_whatever_the_arrival_order(): void
    {
        $this->signIn();
        $this->putJson(self::BOOKMARKS.'/2:255', ['updated_at' => '2026-12-29T08:00:00Z']);
        $this->deleteJson(self::BOOKMARKS.'/2:255', ['updated_at' => '2026-12-29T09:00:00Z'])
            ->assertJsonPath('data.is_bookmarked', false);

        // Perubahan lama dari HP lain baru tiba sekarang.
        $this->putJson(self::BOOKMARKS.'/2:255', ['updated_at' => '2026-12-29T08:30:00Z'])
            ->assertOk()
            ->assertJsonPath('data.is_bookmarked', false)
            ->assertJsonPath('data.updated_at', '2026-12-29T09:00:00.000Z');

        $this->putJson(self::BOOKMARKS.'/2:255', ['updated_at' => '2026-12-29T09:30:00Z'])
            ->assertJsonPath('data.is_bookmarked', true);
        $this->assertDatabaseCount('quran_bookmarks', 1);
    }

    public function test_a_fast_phone_clock_does_not_block_later_changes(): void
    {
        $this->signIn();
        $this->putJson(self::BOOKMARKS.'/1:1', ['updated_at' => '2030-01-01T00:00:00Z'])
            ->assertJsonPath('data.updated_at', '2026-12-29T10:00:00.000Z');

        $this->travel(1)->minutes();
        $this->deleteJson(self::BOOKMARKS.'/1:1')->assertJsonPath('data.is_bookmarked', false);
    }

    public function test_sync_applies_offline_changes_and_returns_the_full_list(): void
    {
        $this->signIn();
        $this->putJson(self::BOOKMARKS.'/1:1', ['updated_at' => '2026-12-29T07:00:00Z']);
        $this->putJson(self::BOOKMARKS.'/1:2', ['updated_at' => '2026-12-29T07:00:00Z']);

        $changes = ['changes' => [
            ['verse_key' => '1:1', 'deleted' => true, 'updated_at' => '2026-12-29T08:00:00Z'],
            ['verse_key' => '1:2', 'deleted' => true, 'updated_at' => '2026-12-29T06:00:00Z'],
            // Ayat yang sama dua kali: yang terbaru menang walau urutannya terbalik.
            ['verse_key' => '3:5', 'updated_at' => '2026-12-29T08:30:00Z'],
            ['verse_key' => '3:5', 'deleted' => true, 'updated_at' => '2026-12-29T08:10:00Z'],
        ]];

        // Pengiriman ulang tidak mengubah hasil.
        foreach ([1, 2] as $attempt) {
            $this->postJson(self::BOOKMARKS.'/sync', $changes)
                ->assertOk()
                ->assertJsonPath('count', 2)
                ->assertJsonPath('data.0.verse_key', '3:5')
                ->assertJsonPath('data.1.verse_key', '1:2');
        }

        $this->postJson(self::BOOKMARKS.'/sync', ['changes' => []])->assertOk()->assertJsonPath('count', 2);
    }

    public function test_sync_saves_nothing_when_one_change_is_invalid(): void
    {
        $this->signIn();
        $this->postJson(self::BOOKMARKS.'/sync', ['changes' => [
            ['verse_key' => '1:1', 'updated_at' => '2026-12-29T08:00:00Z'],
            ['verse_key' => '1:8', 'updated_at' => '2026-12-29T08:00:00Z'],
        ]])->assertUnprocessable()->assertJsonValidationErrors('changes.1.verse_key');
        $this->postJson(self::BOOKMARKS.'/sync')->assertUnprocessable();
        $this->postJson(self::BOOKMARKS.'/sync', ['changes' => ['1:1']])->assertUnprocessable();
        $this->postJson(self::BOOKMARKS.'/sync', ['changes' => array_fill(0, 501, [
            'verse_key' => '1:1', 'updated_at' => '2026-12-29T08:00:00Z',
        ])])->assertUnprocessable();

        $this->assertDatabaseCount('quran_bookmarks', 0);
    }

    public function test_last_read_keeps_the_newest_position(): void
    {
        $this->signIn();
        $this->getJson(self::LAST_READ)->assertOk()->assertExactJson(['success' => true, 'data' => null]);

        $expected = ['success' => true, 'data' => [
            'verse_key' => '2:255',
            'chapter_id' => 2,
            'verse_number' => 255,
            'page_number' => 42,
            'updated_at' => '2026-12-29T09:00:00.000Z',
        ]];
        $this->putJson(self::LAST_READ, ['verse_key' => '2:255', 'page_number' => 42, 'updated_at' => '2026-12-29T09:00:00Z'])
            ->assertOk()->assertExactJson($expected);
        $this->putJson(self::LAST_READ, ['verse_key' => '1:1', 'updated_at' => '2026-12-29T08:00:00Z'])
            ->assertOk()->assertExactJson($expected);

        $this->putJson(self::LAST_READ, ['verse_key' => '3:1'])->assertJsonPath('data.page_number', null);
        $this->getJson(self::LAST_READ)->assertJsonPath('data.verse_key', '3:1');

        $this->signIn();
        $this->getJson(self::LAST_READ)->assertJsonPath('data', null);
    }

    #[DataProvider('invalidLastReads')]
    public function test_invalid_last_read_is_rejected(array $payload, string $field): void
    {
        $this->signIn();
        $this->putJson(self::LAST_READ, $payload)
            ->assertUnprocessable()
            ->assertJsonPath('success', false)
            ->assertJsonValidationErrors($field);
    }

    public static function invalidLastReads(): array
    {
        return [
            'tanpa ayat' => [[], 'verse_key'],
            'ayat bukan teks' => [['verse_key' => ['1:1']], 'verse_key'],
            'ayat melebihi surah' => [['verse_key' => '1:8'], 'verse_key'],
            'surah 115' => [['verse_key' => '115:1'], 'verse_key'],
            'halaman 605' => [['verse_key' => '1:1', 'page_number' => 605], 'page_number'],
            'waktu tanpa zona' => [['verse_key' => '1:1', 'updated_at' => '2026-12-29T08:00:00'], 'updated_at'],
            'tanggal tidak ada' => [['verse_key' => '1:1', 'updated_at' => '2026-02-30T08:00:00Z'], 'updated_at'],
        ];
    }

    public function test_invalid_bookmark_verse_is_rejected(): void
    {
        $this->signIn();

        foreach (['1:8', '0:1', '115:1', 'abc'] as $key) {
            $this->putJson(self::BOOKMARKS."/{$key}")->assertUnprocessable()->assertJsonPath('success', false);
        }
    }

    public function test_every_verse_of_the_quran_is_accepted(): void
    {
        $count = 0;

        for ($chapter = 1; $chapter <= 115; $chapter++) {
            for ($verse = 1; VerseKey::tryParse("{$chapter}:{$verse}"); $verse++) {
                $count++;
            }
        }

        $this->assertSame(6236, $count);
    }

    private function signIn(): void
    {
        Sanctum::actingAs(User::create(['name' => 'Tamu']));
    }
}
