<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        RateLimiter::for('quran', fn (Request $request) => Limit::perMinute(
            (int) config('services.quran_foundation.rate_limit')
        )->by($request->ip()));

        // Longgar karena banyak pengguna seluler berbagi satu IP operator.
        RateLimiter::for('guest', fn (Request $request) => Limit::perMinute(30)->by($request->ip()));

        RateLimiter::for('me', fn (Request $request) => Limit::perMinute(120)->by($request->user()->id));
    }
}
