<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        // Seluruh id mengikuti id provider.
        Schema::create('quran_search_chapters', function (Blueprint $table) {
            $table->unsignedInteger('id')->primary();
            $table->string('name_simple');
            $table->string('name_arabic');
            $table->string('translated_name')->nullable();
            $table->string('revelation_place')->nullable();
            $table->unsignedInteger('verses_count');
        });

        Schema::create('quran_search_verses', function (Blueprint $table) {
            $table->unsignedInteger('id')->primary();
            $table->unsignedInteger('chapter_id');
            $table->unsignedInteger('verse_number');
            $table->unsignedInteger('page_number')->nullable();
            $table->text('text_qpc_hafs');
            $table->text('search_text');

            $table->unique(['chapter_id', 'verse_number']);
        });

        Schema::create('quran_search_translations', function (Blueprint $table) {
            $table->unsignedInteger('resource_id');
            $table->unsignedInteger('verse_id');
            $table->text('text');
            $table->text('search_text');

            $table->primary(['resource_id', 'verse_id']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('quran_search_translations');
        Schema::dropIfExists('quran_search_verses');
        Schema::dropIfExists('quran_search_chapters');
    }
};
