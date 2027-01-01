<?php

namespace Tests\Feature\Me;

use App\Models\User;
use App\Services\Me\QuranProgressService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class QuranProgressTest extends TestCase
{
    use RefreshDatabase;

    private const URL = '/api/v1/me/quran/progress';

    private const TAHFIDZ = ['scope' => 'juz', 'number' => 30, 'from_last' => true, 'daily_verses' => 5];

    protected function setUp(): void
    {
        parent::setUp();

        $this->travelTo('2027-01-01T10:00:00Z');
    }

    public function test_private_data_needs_a_token(): void
    {
        $this->getJson(self::URL)->assertUnauthorized();
        $this->postJson(self::URL.'/sync', ['changes' => []])->assertUnauthorized();
    }

    public function test_progress_is_grouped_per_day_and_kept_per_user(): void
    {
        $this->signIn();
        $this->sync([$this->page(9)]);

        $this->signIn();
        $this->getJson(self::URL)->assertExactJson(['success' => true, 'data' => [
            'khatam' => [], 'tahfidz' => [], 'murajaah' => [],
            'targets' => ['khatam' => null, 'tahfidz' => null],
            'latest_at' => null,
        ]]);

        $changes = [
            $this->page(3),
            $this->page(2, on: '2026-12-31'),
            $this->page(1, on: '2026-12-31'),
            $this->page(1, khatam: 2),
            $this->change('tahfidz', 114, 6, at: '08:20'),
            $this->change('murajaah', 114, 0),
        ];
        $targets = [
            'khatam' => ['daily_pages' => 7, 'updated_at' => '2027-01-01T09:00:00Z'],
            'tahfidz' => [...self::TAHFIDZ, 'updated_at' => '2027-01-01T09:00:00Z'],
        ];

        // Pengiriman ulang tidak mengubah hasil.
        foreach ([1, 2] as $attempt) {
            $this->sync($changes, $targets)->assertExactJson(['success' => true, 'data' => [
                'khatam' => [
                    ['group' => 1, 'days' => [
                        ['date' => '2026-12-31', 'items' => [1, 2]],
                        ['date' => '2027-01-01', 'items' => [3]],
                    ]],
                    ['group' => 2, 'days' => [['date' => '2027-01-01', 'items' => [1]]]],
                ],
                'tahfidz' => [['group' => 114, 'days' => [['date' => '2027-01-01', 'items' => [6]]]]],
                'murajaah' => [['group' => 114, 'days' => [['date' => '2027-01-01', 'items' => [0]]]]],
                'targets' => [
                    'khatam' => ['daily_pages' => 7, 'updated_at' => '2027-01-01T09:00:00.000Z'],
                    'tahfidz' => [...self::TAHFIDZ, 'updated_at' => '2027-01-01T09:00:00.000Z'],
                ],
                'latest_at' => '2027-01-01T08:20:00.000Z',
            ]]);
        }
    }

    public function test_the_newest_change_wins_whatever_the_arrival_order(): void
    {
        $this->signIn();
        $this->sync([$this->page(5, at: '08:00'), $this->page(5, marked: false, at: '09:00')])
            ->assertJsonPath('data.khatam', []);

        // Perubahan lama dari HP lain baru tiba sekarang.
        $this->sync([$this->page(5, at: '08:30')])->assertJsonPath('data.khatam', []);
        $this->sync([$this->page(5, at: '09:30')])->assertJsonPath('data.khatam.0.days.0.items', [5]);
        $this->assertDatabaseCount('quran_progress_marks', 1);
    }

    public function test_pages_keep_their_first_day_but_reviews_move_to_the_last(): void
    {
        $this->signIn();
        $this->sync([
            $this->page(5, on: '2026-12-30'),
            $this->change('murajaah', 112, 0, on: '2026-12-30'),
        ]);
        $this->sync([$this->page(5, at: '09:00'), $this->change('murajaah', 112, 0, at: '09:00')])
            ->assertJsonPath('data.khatam.0.days', [['date' => '2026-12-30', 'items' => [5]]])
            ->assertJsonPath('data.murajaah.0.days', [['date' => '2027-01-01', 'items' => [0]]]);

        // Setelah dibatalkan, hari yang baru yang dipakai.
        $this->sync([$this->page(5, marked: false, at: '09:10'), $this->page(5, at: '09:20')])
            ->assertJsonPath('data.khatam.0.days.0.date', '2027-01-01');
    }

    public function test_a_fast_phone_clock_does_not_block_later_changes(): void
    {
        $this->signIn();
        $this->sync(
            [[...$this->page(5), 'updated_at' => '2030-01-01T00:00:00Z']],
            ['khatam' => ['daily_pages' => 7, 'updated_at' => '2030-01-01T00:00:00Z']],
        )
            ->assertJsonPath('data.latest_at', '2027-01-01T10:00:00.000Z')
            ->assertJsonPath('data.targets.khatam.updated_at', '2027-01-01T10:00:00.000Z');

        $this->travel(1)->minutes();
        $this->sync(
            [[...$this->page(5, marked: false), 'updated_at' => '2027-01-01T10:01:00Z']],
            ['khatam' => ['daily_pages' => null, 'updated_at' => '2027-01-01T10:01:00Z']],
        )
            ->assertJsonPath('data.khatam', [])
            ->assertJsonPath('data.targets.khatam.daily_pages', null);

        // Target lama dari HP lain tidak berlaku lagi.
        $this->sync([], ['khatam' => ['daily_pages' => 4, 'updated_at' => '2027-01-01T09:00:00Z']])
            ->assertJsonPath('data.targets.khatam.daily_pages', null);
    }

    #[DataProvider('invalidPayloads')]
    public function test_invalid_changes_are_rejected_and_nothing_is_saved(array $payload, string $field): void
    {
        $this->signIn();
        $this->postJson(self::URL.'/sync', $payload)->assertUnprocessable()->assertJsonValidationErrors($field);
        $this->assertDatabaseCount('quran_progress_marks', 0);
        $this->assertDatabaseCount('quran_progress_targets', 0);
    }

    public static function invalidPayloads(): array
    {
        $at = '2027-01-01T09:00:00Z';
        $valid = ['kind' => 'khatam', 'group' => 1, 'item' => 1, 'marked' => true, 'date' => '2027-01-01', 'updated_at' => $at];
        $with = fn (array $change) => ['changes' => [$valid, [...$valid, ...$change]]];
        $target = fn (string $kind, array $settings) => ['changes' => [$valid], 'targets' => [$kind => [...$settings, 'updated_at' => $at]]];

        return [
            'tanpa changes' => [[], 'changes'],
            'bukan array' => [['changes' => ['x']], 'changes.0'],
            'terlalu banyak' => [['changes' => array_fill(0, 501, $valid)], 'changes'],
            'jenis' => [$with(['kind' => 'lain']), 'changes.1.kind'],
            'halaman 0' => [$with(['item' => 0]), 'changes.1'],
            'halaman 605' => [$with(['item' => 605]), 'changes.1.item'],
            'khatam 0' => [$with(['group' => 0]), 'changes.1.group'],
            'ayat 114:7' => [$with(['kind' => 'tahfidz', 'group' => 114, 'item' => 7]), 'changes.1'],
            'murajaah surah 115' => [$with(['kind' => 'murajaah', 'group' => 115, 'item' => 0]), 'changes.1'],
            'tanggal' => [$with(['date' => '2027-02-30']), 'changes.1.date'],
            'waktu tanpa zona' => [$with(['updated_at' => '2027-01-01T09:00:00']), 'changes.1.updated_at'],
            'target lain' => [$target('lain', []), 'targets'],
            'target 0' => [$target('khatam', ['daily_pages' => 0]), 'targets.khatam.daily_pages'],
            'target kosong' => [$target('khatam', []), 'targets.khatam.daily_pages'],
            'target tanpa waktu' => [['changes' => [$valid], 'targets' => ['khatam' => ['daily_pages' => 3]]], 'targets.khatam.updated_at'],
            'juz 31' => [$target('tahfidz', [...self::TAHFIDZ, 'number' => 31]), 'targets.tahfidz.number'],
            'surah tanpa nomor' => [$target('tahfidz', [...self::TAHFIDZ, 'scope' => 'surah', 'number' => null]), 'targets.tahfidz.number'],
        ];
    }

    public function test_guest_progress_joins_the_running_khatam_of_the_account(): void
    {
        $service = app(QuranProgressService::class);
        $account = User::create(['name' => 'Budi']);
        $guest = User::create(['name' => 'Tamu']);
        $service->applyChanges($account, array_map(fn (int $page) => $this->page($page, on: '2026-12-01'), range(1, 604)));
        $service->applyChanges($account, [
            $this->page(1, khatam: 2, on: '2026-12-02'),
            $this->change('tahfidz', 1, 1, on: '2026-12-02'),
        ]);
        $service->saveTarget($account, 'khatam', ['daily_pages' => 4], '2027-01-01T07:00:00Z');
        $service->applyChanges($guest, [
            $this->page(1, on: '2026-12-20'),
            $this->page(2, on: '2026-12-20'),
            $this->page(3, marked: false),
            $this->change('tahfidz', 1, 2, on: '2026-12-20'),
        ]);
        $service->saveTarget($guest, 'khatam', ['daily_pages' => 7], '2027-01-01T08:00:00Z');

        $service->copy($guest, $account);

        Sanctum::actingAs($account);
        $this->getJson(self::URL)
            ->assertJsonCount(2, 'data.khatam')
            ->assertJsonCount(1, 'data.khatam.0.days')
            ->assertJsonCount(604, 'data.khatam.0.days.0.items')
            ->assertJsonPath('data.khatam.1.days', [
                ['date' => '2026-12-02', 'items' => [1]],
                ['date' => '2026-12-20', 'items' => [2]],
            ])
            ->assertJsonPath('data.tahfidz.0.days.*.items', [[1], [2]])
            ->assertJsonPath('data.targets.khatam.daily_pages', 7);
    }

    public function test_a_resent_copy_of_the_same_khatam_is_not_counted_twice(): void
    {
        $service = app(QuranProgressService::class);
        $account = User::create(['name' => 'Budi']);
        $guest = User::create(['name' => 'Tamu']);
        $finished = array_map(fn (int $page) => $this->page($page, on: '2026-12-01'), range(1, 604));
        $service->applyChanges($account, [...$finished, $this->page(1, khatam: 2)]);
        $service->applyChanges($guest, [...$finished, $this->page(1, khatam: 2), $this->page(2, khatam: 2)]);

        $service->copy($guest, $account);

        Sanctum::actingAs($account);
        $this->getJson(self::URL)
            ->assertJsonCount(2, 'data.khatam')
            ->assertJsonPath('data.khatam.1.days.0.items', [1, 2]);
    }

    private function page(int $page, int $khatam = 1, bool $marked = true, string $on = '2027-01-01', string $at = '08:00'): array
    {
        return $this->change('khatam', $khatam, $page, $marked, $on, $at);
    }

    private function change(string $kind, int $group, int $item, bool $marked = true, string $on = '2027-01-01', string $at = '08:00'): array
    {
        return [
            'kind' => $kind, 'group' => $group, 'item' => $item, 'marked' => $marked,
            'date' => $on, 'updated_at' => "2027-01-01T{$at}:00Z",
        ];
    }

    private function sync(array $changes, array $targets = [])
    {
        return $this->postJson(self::URL.'/sync', ['changes' => $changes, 'targets' => $targets])->assertOk();
    }

    private function signIn(): void
    {
        Sanctum::actingAs(User::create(['name' => 'Tamu']));
    }
}
