<?php

use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\V1\Quran\ChapterController;
use App\Http\Controllers\Api\V1\Quran\PageController;
use App\Http\Controllers\Api\V1\Quran\ResourceController;
use App\Http\Controllers\Api\V1\Quran\MushafController;
use App\Http\Controllers\Api\V1\Quran\MushafCatalogController;
use App\Http\Controllers\Api\V1\Quran\VerseController;
use App\Http\Controllers\Api\V1\Quran\NavigationController;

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

    // Quran
    Route::prefix('quran')->name('quran.')->group(function () {
        Route::get('/chapters', [ChapterController::class, 'index'])
            ->name('chapters.index');

        Route::get('/pages/{page}', [PageController::class, 'show'])
            ->whereNumber('page')
            ->name('pages.show');

        Route::prefix('resources')->name('resources.')->group(function () {
            Route::get('/translations', [ResourceController::class, 'translations']);
            Route::get('/tafsirs', [ResourceController::class, 'tafsirs']);
            Route::get('/recitations', [ResourceController::class, 'recitations']);
            Route::get('/chapter-reciters', [ResourceController::class, 'chapterReciters']);
            Route::get('/languages', [ResourceController::class, 'languages']);
        });

        Route::prefix('mushafs')->name('mushafs.')->group(function () {

            Route::get('/', [
                MushafCatalogController::class,
                'index'
            ])->name('index');

            Route::get('/{id}/pages/{page}', [
                MushafCatalogController::class,
                'page'
            ])->whereNumber('id')
                ->whereNumber('page')
                ->name('page');

            Route::get('/{id}/pages', [
                MushafCatalogController::class,
                'pages'
            ])->whereNumber('id')
                ->name('pages');

            Route::get('/{id}', [
                MushafCatalogController::class,
                'show'
            ])->whereNumber('id')
                ->name('show');
        });

        Route::prefix('verses')->name('verses.')->group(function () {

            Route::get('/by-chapter/{chapter}', [
                VerseController::class,
                'byChapter'
            ])->whereNumber('chapter')->name('by-chapter');

            Route::get('/by-key/{verseKey}', [
                VerseController::class,
                'byKey'
            ])->where('verseKey', '[0-9]+:[0-9]+')
                ->name('by-key');

            Route::get('/by-page/{page}', [
                VerseController::class,
                'byPage'
            ])->whereNumber('page')->name('by-page');
        });

        Route::prefix('navigation')->name('navigation.')->group(function () {
            Route::get('/', [NavigationController::class, 'index'])->name('index');
            Route::get('/{type}', [NavigationController::class, 'list'])->name('list');
            Route::get('/{type}/{number}/verses', [NavigationController::class, 'verses'])->name('verses');
        });
    });
});
