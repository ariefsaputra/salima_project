<?php

use App\Http\Controllers\LegalController;
use Illuminate\Support\Facades\Route;

Route::view('/', 'landing.home')->name('landing.home');

// Kedua alamat ini terdaftar di Google Auth Platform. Jangan diubah.
Route::get('/privasi', [LegalController::class, 'privacy'])->name('legal.privacy');
Route::get('/ketentuan', [LegalController::class, 'terms'])->name('legal.terms');
