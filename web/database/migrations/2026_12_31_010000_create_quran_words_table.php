<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Susunan setiap kata dari Quranic Arabic Corpus, diisi `quran:words-import`.
     */
    public function up(): void
    {
        Schema::create('quran_words', function (Blueprint $table) {
            $table->unsignedSmallInteger('chapter_id');
            $table->unsignedSmallInteger('verse_number');
            $table->unsignedSmallInteger('position');
            // Transliterasi Buckwalter dari korpus, supaya pencocokannya tidak
            // bergantung pada collation huruf Arab di database.
            $table->string('root', 16)->nullable()->index();
            $table->json('segments');

            $table->primary(['chapter_id', 'verse_number', 'position']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('quran_words');
    }
};
