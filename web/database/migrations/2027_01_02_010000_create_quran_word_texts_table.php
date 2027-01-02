<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Teks dan arti setiap kata dari Quran Foundation, diisi `quran:word-texts-sync`.
     *
     * Dipisah dari `quran_words`, karena `quran:words-import` mengganti seluruh
     * isi tabel itu.
     */
    public function up(): void
    {
        Schema::create('quran_word_texts', function (Blueprint $table) {
            $table->unsignedSmallInteger('chapter_id');
            $table->unsignedSmallInteger('verse_number');
            $table->unsignedSmallInteger('position');
            // Halaman Mushaf QCF V2.
            $table->unsignedSmallInteger('page_number')->nullable();
            $table->string('text');
            $table->text('meaning')->nullable();

            $table->primary(['chapter_id', 'verse_number', 'position']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('quran_word_texts');
    }
};
