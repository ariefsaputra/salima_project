<?php

namespace Tests\Feature\Auth;

use App\Models\User;
use App\Services\Me\QuranProgressService;
use App\Services\Me\QuranReadingService;
use App\Services\Quran\VerseKey;
use Firebase\JWT\JWT;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Factory;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use OpenSSLAsymmetricKey;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class GoogleSignInTest extends TestCase
{
    use RefreshDatabase;

    private const URL = '/api/v1/auth/google';

    private const CLIENT_ID = 'salima-web.apps.googleusercontent.com';

    private static OpenSSLAsymmetricKey $key;

    public static function setUpBeforeClass(): void
    {
        parent::setUpBeforeClass();
        self::$key = self::newKey();
    }

    protected function setUp(): void
    {
        parent::setUp();

        config(['services.google.client_id' => self::CLIENT_ID]);
        Http::preventStrayRequests();
        Http::fake(['www.googleapis.com/oauth2/v3/certs' => fn () => Http::response(
            $this->publicKeys(),
            200,
            ['Cache-Control' => 'public, max-age=600'],
        )]);
    }

    public function test_client_id_is_served_to_the_app(): void
    {
        $this->getJson(self::URL)->assertOk()->assertExactJson([
            'success' => true,
            'data' => ['client_id' => self::CLIENT_ID],
        ]);
    }

    public function test_sign_in_reports_when_it_is_not_configured(): void
    {
        config(['services.google.client_id' => null]);

        $this->getJson(self::URL)->assertStatus(503)->assertJsonPath('success', false);
        $this->postJson(self::URL, ['id_token' => $this->idToken()])->assertStatus(503);
        $this->postJson(self::URL)->assertUnprocessable()->assertJsonValidationErrors('id_token');
    }

    public function test_guest_becomes_the_google_account_and_keeps_the_data(): void
    {
        [$guest, $guestToken] = $this->guest();
        $this->bookmark($guest, '2:255', '2026-12-01T00:00:00Z');

        $response = $this->signIn($guestToken)
            ->assertOk()
            ->assertJsonPath('data.user', [
                'id' => $guest->id,
                'is_guest' => false,
                'name' => 'Budi',
                'email' => 'budi@gmail.com',
            ]);

        $this->assertDatabaseCount('users', 1);
        $this->withToken($response->json('data.token'))
            ->getJson('/api/v1/me/quran/bookmarks')
            ->assertOk()
            ->assertJsonPath('data.0.verse_key', '2:255');
        $this->assertTokenRejected($guestToken);
    }

    public function test_guest_data_is_merged_into_an_existing_google_account(): void
    {
        $account = User::create(['name' => 'Budi', 'google_id' => 'google-1']);
        [$guest, $guestToken] = $this->guest();
        $this->bookmark($account, '1:1', '2026-12-01T00:00:00Z');
        $this->bookmark($account, '1:2', '2026-12-05T00:00:00Z', deleted: true);
        $this->bookmark($guest, '1:1', '2026-12-06T00:00:00Z', deleted: true);
        $this->bookmark($guest, '1:2', '2026-12-04T00:00:00Z');
        $this->bookmark($guest, '1:3', '2026-12-04T00:00:00.123Z');
        $this->lastRead($account, '2:1', '2026-12-02T00:00:00Z');
        $this->lastRead($guest, '3:1', '2026-12-03T00:00:00Z');
        $this->readPage($account, 1);
        $this->readPage($guest, 2);

        $response = $this->signIn($guestToken)->assertOk()->assertJsonPath('data.user.id', $account->id);

        // 1:1 tetap ada: yang dihapus tamu adalah bookmark miliknya sendiri.
        // 1:2 tetap terhapus: penghapusan di akun lebih baru.
        $this->withToken($response->json('data.token'))
            ->getJson('/api/v1/me/quran/bookmarks')
            ->assertJsonPath('data.*.verse_key', ['1:3', '1:1'])
            ->assertJsonPath('data.0.updated_at', '2026-12-04T00:00:00.123Z');
        $this->getJson('/api/v1/me/quran/last-read')->assertJsonPath('data.verse_key', '3:1');
        $this->getJson('/api/v1/me/quran/progress')->assertJsonPath('data.khatam.0.days.0.items', [1, 2]);
        $this->assertDatabaseMissing('users', ['id' => $guest->id]);
        $this->assertTokenRejected($guestToken);
    }

    public function test_older_guest_position_does_not_replace_the_account_position(): void
    {
        $account = User::create(['name' => 'Budi', 'google_id' => 'google-1']);
        [$guest, $guestToken] = $this->guest();
        $this->lastRead($account, '2:1', '2026-12-03T00:00:00Z');
        $this->lastRead($guest, '3:1', '2026-12-02T00:00:00Z');

        $this->signIn($guestToken)->assertOk();

        $this->assertSame('2:1', app(QuranReadingService::class)->lastRead($account)->verseKey());
    }

    public function test_sign_in_without_a_guest_token_opens_the_same_account_every_time(): void
    {
        $first = $this->signIn()->assertOk();
        $second = $this->signIn('1|tidak-berlaku')->assertOk();

        $this->assertSame($first->json('data.user.id'), $second->json('data.user.id'));
        $this->assertDatabaseCount('users', 1);
        // HP pertama tetap masuk, dan kunci Google cukup diambil sekali.
        $this->withToken($first->json('data.token'))->getJson('/api/v1/me/quran/last-read')->assertOk();
        Http::assertSentCount(1);
    }

    public function test_token_of_another_google_account_is_left_alone(): void
    {
        $budi = $this->signIn();
        $siti = $this->signIn($budi->json('data.token'), ['sub' => 'google-2', 'email' => 'siti@gmail.com']);

        $this->assertNotSame($budi->json('data.user.id'), $siti->json('data.user.id'));
        $this->withToken($budi->json('data.token'))->getJson('/api/v1/me/quran/last-read')->assertOk();
    }

    public function test_an_email_that_changed_owner_does_not_open_the_old_account(): void
    {
        $old = $this->signIn();
        $new = $this->signIn(claims: ['sub' => 'google-2'])->assertOk();

        $this->assertNotSame($old->json('data.user.id'), $new->json('data.user.id'));
        $this->assertDatabaseHas('users', ['google_id' => 'google-1', 'email' => null]);
        $this->assertDatabaseHas('users', ['google_id' => 'google-2', 'email' => 'budi@gmail.com']);
    }

    public function test_unverified_email_and_missing_name_are_tolerated(): void
    {
        $this->signIn(claims: ['email_verified' => false, 'name' => null])
            ->assertOk()
            ->assertJsonPath('data.user.email', null)
            ->assertJsonPath('data.user.name', 'Pengguna Salima')
            ->assertJsonPath('data.user.is_guest', false);
    }

    #[DataProvider('rejectedClaims')]
    public function test_token_with_wrong_claims_is_rejected(array $claims): void
    {
        $this->signIn(claims: $claims)->assertUnprocessable()->assertJsonPath('success', false);
        $this->assertDatabaseCount('users', 0);
    }

    public static function rejectedClaims(): array
    {
        return [
            'untuk aplikasi lain' => [['aud' => 'aplikasi-lain.apps.googleusercontent.com']],
            'bukan dari Google' => [['iss' => 'https://accounts.example.com']],
            'kedaluwarsa' => [['exp' => time() - 3600]],
            'tanpa masa berlaku' => [['exp' => null]],
            'tanpa pengenal' => [['sub' => null]],
        ];
    }

    public function test_token_with_a_wrong_signature_is_rejected(): void
    {
        [, $guestToken] = $this->guest();

        $forged = [
            'kunci lain' => JWT::encode($this->claims(), self::newKey(), 'RS256', 'key-1'),
            'kid asing' => JWT::encode($this->claims(), self::$key, 'RS256', 'key-9'),
            'kunci publik sebagai HMAC' => JWT::encode(
                $this->claims(), openssl_pkey_get_details(self::$key)['key'], 'HS256', 'key-1'
            ),
            'bukan JWT' => 'abc',
        ];

        foreach ($forged as $case => $token) {
            $status = $this->withToken($guestToken)->postJson(self::URL, ['id_token' => $token])->status();
            $this->assertSame(422, $status, $case);
        }
        $this->assertDatabaseMissing('users', ['google_id' => 'google-1']);
    }

    public function test_unreachable_google_is_a_502_and_is_not_cached(): void
    {
        Http::swap(new Factory);
        Http::fakeSequence('www.googleapis.com/*')->push(status: 500)->push($this->publicKeys());

        $this->signIn()->assertStatus(502)->assertJsonPath('success', false);
        $this->signIn()->assertOk();
    }

    public function test_logout_revokes_only_this_device(): void
    {
        $first = $this->signIn()->json('data.token');
        $second = $this->signIn()->json('data.token');

        $this->forgetUser();
        $this->withToken($first)->postJson('/api/v1/auth/logout')->assertOk()->assertJsonPath('success', true);

        $this->assertTokenRejected($first);
        $this->forgetUser();
        $this->withToken($second)->getJson('/api/v1/me/quran/last-read')->assertOk();
    }

    public function test_guest_cannot_log_out(): void
    {
        [, $token] = $this->guest();

        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertUnprocessable();
        $this->assertDatabaseCount('personal_access_tokens', 1);
    }

    public function test_deleting_the_account_removes_its_data_on_every_device(): void
    {
        $first = $this->signIn()->json('data.token');
        $second = $this->signIn()->json('data.token');
        $user = User::query()->where('google_id', 'google-1')->sole();
        $this->bookmark($user, '2:255', '2026-12-01T00:00:00Z');
        $this->lastRead($user, '2:1', '2026-12-01T00:00:00Z');
        $this->readPage($user, 1);
        app(QuranProgressService::class)->saveTarget($user, 'khatam', ['daily_pages' => 7], '2026-12-01T00:00:00Z');

        [$other, $otherToken] = $this->guest();
        $this->bookmark($other, '1:1', '2026-12-01T00:00:00Z');

        $this->deleteAccount($first)->assertOk()->assertExactJson(['success' => true, 'data' => null]);

        $this->assertTokenRejected($first);
        $this->assertTokenRejected($second);
        $this->assertSame([$other->id], User::query()->pluck('id')->all());
        $this->assertDatabaseCount('personal_access_tokens', 1);
        $this->assertSame([$other->id], DB::table('quran_bookmarks')->pluck('user_id')->all());
        $this->assertDatabaseCount('quran_last_reads', 0);
        $this->assertDatabaseCount('quran_progress_marks', 0);
        $this->assertDatabaseCount('quran_progress_targets', 0);

        // Masuk lagi dengan akun Google yang sama membuat akun kosong.
        $again = $this->signIn()->assertOk()->json('data.token');
        $this->withToken($again)->getJson('/api/v1/me/quran/bookmarks')->assertJsonPath('data', []);
    }

    public function test_guest_can_delete_the_account(): void
    {
        [$guest, $token] = $this->guest();
        $this->bookmark($guest, '1:1', '2026-12-01T00:00:00Z');

        $this->deleteAccount($token)->assertOk();

        $this->assertDatabaseCount('users', 0);
        $this->assertDatabaseCount('quran_bookmarks', 0);
        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_deleting_an_account_needs_a_valid_token(): void
    {
        $this->guest();

        $this->deleteJson('/api/v1/me')->assertUnauthorized()->assertJsonPath('success', false);
        $this->deleteAccount('1|tidak-berlaku')->assertUnauthorized();
        $this->assertDatabaseCount('users', 1);
    }

    private function deleteAccount(string $token)
    {
        $this->forgetUser();

        return $this->withToken($token)->deleteJson('/api/v1/me');
    }

    private function signIn(?string $token = null, array $claims = [])
    {
        $this->forgetUser();
        $this->flushHeaders();

        return $this->withHeaders($token === null ? [] : ['Authorization' => "Bearer {$token}"])
            ->postJson(self::URL, ['id_token' => $this->idToken($claims)]);
    }

    private function assertTokenRejected(string $token): void
    {
        $this->forgetUser();
        $this->withToken($token)->getJson('/api/v1/me/quran/last-read')->assertUnauthorized();
    }

    /** Guard mengingat pengguna antarpermintaan di dalam satu tes. */
    private function forgetUser(): void
    {
        $this->app['auth']->forgetGuards();
    }

    /** @return array{User, string} */
    private function guest(): array
    {
        $data = $this->postJson('/api/v1/auth/guest')->assertCreated()->json('data');

        return [User::findOrFail($data['user']['id']), $data['token']];
    }

    private function bookmark(User $user, string $verseKey, string $at, bool $deleted = false): void
    {
        app(QuranReadingService::class)->applyBookmarkChanges($user, [
            ['verse_key' => $verseKey, 'deleted' => $deleted, 'updated_at' => $at],
        ]);
    }

    private function lastRead(User $user, string $verseKey, string $at): void
    {
        app(QuranReadingService::class)->saveLastRead($user, VerseKey::tryParse($verseKey), 1, $at);
    }

    private function readPage(User $user, int $page): void
    {
        app(QuranProgressService::class)->applyChanges($user, [[
            'kind' => 'khatam', 'group' => 1, 'item' => $page, 'marked' => true, 'date' => '2026-12-01', 'updated_at' => '2026-12-01T00:00:00Z',
        ]]);
    }

    private function idToken(array $claims = []): string
    {
        return JWT::encode($this->claims($claims), self::$key, 'RS256', 'key-1');
    }

    private function claims(array $claims = []): array
    {
        return array_filter([
            'iss' => 'https://accounts.google.com',
            'aud' => self::CLIENT_ID,
            'azp' => 'salima-android.apps.googleusercontent.com',
            'sub' => 'google-1',
            'email' => 'budi@gmail.com',
            'email_verified' => true,
            'name' => 'Budi',
            'iat' => time(),
            'exp' => time() + 3600,
            ...$claims,
        ], fn ($value) => $value !== null);
    }

    private function publicKeys(): array
    {
        $rsa = openssl_pkey_get_details(self::$key)['rsa'];

        return ['keys' => [[
            'kty' => 'RSA',
            'alg' => 'RS256',
            'use' => 'sig',
            'kid' => 'key-1',
            'n' => JWT::urlsafeB64Encode($rsa['n']),
            'e' => JWT::urlsafeB64Encode($rsa['e']),
        ]]];
    }

    private static function newKey(): OpenSSLAsymmetricKey
    {
        return openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
    }
}
