<?php

use App\Http\Controllers\Api\V1\Auth\GoogleController;
use App\Http\Controllers\Api\V1\Auth\GuestController;
use App\Http\Controllers\Api\V1\Auth\LogoutController;
use App\Http\Controllers\Api\V1\Me\AccountController;
use App\Http\Controllers\Api\V1\Me\BookmarkController;
use App\Http\Controllers\Api\V1\Me\LastReadController;
use App\Http\Controllers\Api\V1\Me\ProgressController;
use App\Http\Controllers\Api\V1\Quran\AudioController;
use App\Http\Controllers\Api\V1\Quran\ChapterController;
use App\Http\Controllers\Api\V1\Quran\MushafCatalogController;
use App\Http\Controllers\Api\V1\Quran\NavigationController;
use App\Http\Controllers\Api\V1\Quran\PageController;
use App\Http\Controllers\Api\V1\Quran\ResourceController;
use App\Http\Controllers\Api\V1\Quran\SearchController;
use App\Http\Controllers\Api\V1\Quran\TafsirController;
use App\Http\Controllers\Api\V1\Quran\VerseController;
use App\Http\Controllers\Api\V1\Quran\WordController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->name('api.v1.')->group(function () {

    // System
    Route::get('/health', function () {
        return response()->json([
            'success' => true,
            'application' => 'Salima',
            'version' => '1.0.0',
            'status' => 'healthy',
        ]);
    })->name('health');

    Route::post('/auth/guest', [GuestController::class, 'store'])
        ->middleware('throttle:auth')
        ->name('auth.guest');

    Route::get('/auth/google', [GoogleController::class, 'show'])
        ->middleware('throttle:auth')
        ->name('auth.google.show');

    Route::post('/auth/google', [GoogleController::class, 'store'])
        ->middleware('throttle:auth')
        ->name('auth.google.store');

    Route::post('/auth/logout', LogoutController::class)
        ->middleware(['auth:sanctum', 'throttle:me'])
        ->name('auth.logout');

    Route::delete('/me', [AccountController::class, 'destroy'])
        ->middleware(['auth:sanctum', 'throttle:me'])
        ->name('me.destroy');

    // Data milik pengguna
    Route::prefix('me/quran')->name('me.quran.')->middleware(['auth:sanctum', 'throttle:me'])->group(function () {
        Route::get('/bookmarks', [BookmarkController::class, 'index'])->name('bookmarks.index');
        Route::post('/bookmarks/sync', [BookmarkController::class, 'sync'])->name('bookmarks.sync');
        Route::put('/bookmarks/{verseKey}', [BookmarkController::class, 'update'])->name('bookmarks.update');
        Route::delete('/bookmarks/{verseKey}', [BookmarkController::class, 'destroy'])->name('bookmarks.destroy');

        Route::get('/last-read', [LastReadController::class, 'show'])->name('last-read.show');
        Route::put('/last-read', [LastReadController::class, 'update'])->name('last-read.update');

        Route::get('/progress', [ProgressController::class, 'show'])->name('progress.show');
        Route::post('/progress/sync', [ProgressController::class, 'sync'])->name('progress.sync');
    });

    // Quran
    Route::prefix('quran')->name('quran.')->middleware('throttle:quran')->group(function () {
        Route::get('/chapters', [ChapterController::class, 'index'])
            ->name('chapters.index');

        Route::get('/search', [SearchController::class, 'index'])
            ->name('search');

        Route::get('/pages/{page}', [PageController::class, 'show'])
            ->where('page', '[0-9]{1,9}')
            ->name('pages.show');

        Route::prefix('resources')->name('resources.')->group(function () {
            Route::get('/translations', [ResourceController::class, 'translations']);
            Route::get('/tafsirs', [ResourceController::class, 'tafsirs']);
            Route::get('/recitations', [ResourceController::class, 'recitations']);
            Route::get('/chapter-reciters', [ResourceController::class, 'chapterReciters']);
            Route::get('/languages', [ResourceController::class, 'languages']);
        });

        // Audio satu surah penuh: {id} dari resources/chapter-reciters.
        Route::get('/chapter-reciters/{id}/chapters/{chapter}', [AudioController::class, 'chapter'])
            ->where(['id' => '[0-9]{1,9}', 'chapter' => '[0-9]{1,9}'])
            ->name('audio.chapter');

        // Audio per ayat: {id} dari resources/recitations.
        Route::prefix('recitations/{id}')->name('audio.')->group(function () {
            Route::get('/verses/{verseKey}', [AudioController::class, 'verse'])
                ->where(['id' => '[0-9]{1,9}', 'verseKey' => '[0-9]+:[0-9]+'])
                ->name('verse');

            Route::get('/chapters/{chapter}/verses', [AudioController::class, 'chapterVerses'])
                ->where(['id' => '[0-9]{1,9}', 'chapter' => '[0-9]{1,9}'])
                ->name('chapter-verses');

            // Berkas yang boleh diunduh ke HP, dari Content Sync.
            Route::get('/chapters/{chapter}/downloads', [AudioController::class, 'downloads'])
                ->where(['id' => '[0-9]{1,9}', 'chapter' => '[0-9]{1,9}'])
                ->name('downloads');
        });

        Route::get('/tafsirs', [TafsirController::class, 'index'])
            ->name('tafsirs.index');

        Route::get('/tafsirs/{id}/verses/{verseKey}', [TafsirController::class, 'show'])
            ->where(['id' => '[a-z-]+', 'verseKey' => '[0-9]+:[0-9]+'])
            ->name('tafsirs.verse');

        Route::prefix('mushafs')->name('mushafs.')->group(function () {

            Route::get('/', [
                MushafCatalogController::class,
                'index',
            ])->name('index');

            Route::get('/{id}/pages/{page}', [
                MushafCatalogController::class,
                'page',
            ])->where('id', '[0-9]{1,9}')
                ->where('page', '[0-9]{1,9}')
                ->name('page');

            Route::get('/{id}/pages', [
                MushafCatalogController::class,
                'pages',
            ])->where('id', '[0-9]{1,9}')
                ->name('pages');

            Route::get('/{id}', [
                MushafCatalogController::class,
                'show',
            ])->where('id', '[0-9]{1,9}')
                ->name('show');
        });

        Route::prefix('verses')->name('verses.')->group(function () {

            Route::get('/by-chapter/{chapter}', [
                VerseController::class,
                'byChapter',
            ])->where('chapter', '[0-9]{1,9}')->name('by-chapter');

            // Arti setiap kata, untuk bacaan surah per kata.
            Route::get('/by-chapter/{chapter}/words', [WordController::class, 'chapter'])
                ->where('chapter', '[0-9]{1,9}')
                ->name('chapter-words');

            Route::get('/by-key/{verseKey}', [
                VerseController::class,
                'byKey',
            ])->where('verseKey', '[0-9]+:[0-9]+')
                ->name('by-key');

            Route::get('/by-page/{page}', [
                VerseController::class,
                'byPage',
            ])->where('page', '[0-9]{1,9}')->name('by-page');

            // Arti, susunan, dan akar setiap kata.
            Route::get('/{verseKey}/words', [WordController::class, 'index'])
                ->where('verseKey', '[0-9]+:[0-9]+')
                ->name('words');

            Route::get('/{verseKey}/words/{position}/related', [WordController::class, 'related'])
                ->where(['verseKey' => '[0-9]+:[0-9]+', 'position' => '[0-9]{1,9}'])
                ->name('related-words');
        });

        Route::prefix('navigation')->name('navigation.')->group(function () {
            Route::get('/', [NavigationController::class, 'index'])->name('index');
            Route::get('/{type}', [NavigationController::class, 'list'])->name('list');
            Route::get('/{type}/{number}/verses', [NavigationController::class, 'verses'])
                ->where('number', '[0-9]{1,9}')
                ->name('verses');
        });
    });
});
