<?php

namespace Tests\Feature\Quran;

use App\Models\QuranSyncState;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class MushafSyncTest extends TestCase
{
    use RefreshDatabase;

    private function fakeSnapshot(int $pagesExpected, int $pagesReceived): void
    {
        config([
            'services.quran_foundation.client_id' => 'test-client',
            'services.quran_foundation.client_secret' => 'test-secret',
            'services.quran_foundation.auth_base_url' => 'https://auth.test',
            'services.quran_foundation.api_base_url' => 'https://api.test',
        ]);

        $records = [[
            'record_type' => 'mushaf',
            'name' => 'QCF V2',
            'pages_count' => $pagesExpected,
        ]];

        for ($page = 1; $page <= $pagesReceived; $page++) {
            $records[] = ['record_type' => 'mushaf_page', 'page_number' => $page];
        }

        Http::preventStrayRequests();
        Http::fake([
            'auth.test/*' => Http::response(['access_token' => 'token']),
            'api.test/content/api/v4/resources/sync*' => Http::response(['sync' => ['sync' => [
                'next_sync_token' => 'next',
                'sync_until_sequence' => 9,
                'mutations' => [[
                    'resource_group' => 'mushafs',
                    'resource_id' => 1,
                    'snapshot_url' => '/api/v4/resources/snapshots/1',
                ]],
            ]]]),
            'api.test/content/api/v4/resources/snapshots/*' => Http::response(['records' => $records]),
        ]);
    }

    public function test_partial_sync_is_reported_and_does_not_advance_the_cursor(): void
    {
        $this->fakeSnapshot(pagesExpected: 4, pagesReceived: 2);

        $this->artisan('quran:mushaf-sync')
            ->expectsOutputToContain('Sinkronisasi PARSIAL: 2 dari 4 halaman')
            ->doesntExpectOutputToContain('Sinkronisasi lengkap')
            ->assertSuccessful();

        $state = QuranSyncState::sole();
        $this->assertNull($state->sync_token);
        $this->assertSame(0, $state->sync_sequence);

        $this->getJson('/api/v1/quran/mushafs/1')
            ->assertOk()
            ->assertJsonPath('data.sync_status', 'partial')
            ->assertJsonPath('data.synced_pages_count', 2);
    }

    public function test_complete_sync_stores_the_cursor(): void
    {
        $this->fakeSnapshot(pagesExpected: 3, pagesReceived: 3);

        $this->artisan('quran:mushaf-sync')
            ->expectsOutputToContain('Sinkronisasi lengkap')
            ->assertSuccessful();

        $state = QuranSyncState::sole();
        $this->assertSame('next', $state->sync_token);
        $this->assertSame(9, $state->sync_sequence);
    }

    public function test_unknown_mushaf_does_not_leak_the_model_name(): void
    {
        $this->getJson('/api/v1/quran/mushafs/99')
            ->assertNotFound()
            ->assertExactJson(['success' => false, 'message' => 'Data tidak ditemukan.']);
    }
}
