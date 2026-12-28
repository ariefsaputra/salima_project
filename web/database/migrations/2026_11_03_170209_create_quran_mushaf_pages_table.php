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
        Schema::create('quran_mushaf_pages', function (Blueprint $table) {
            $table->id();

            $table->foreignId('mushaf_id')
                ->constrained('quran_mushafs')
                ->cascadeOnDelete();

            $table->unsignedInteger('page_number');

            $table->unsignedBigInteger('first_verse_id')->nullable();
            $table->unsignedBigInteger('last_verse_id')->nullable();

            $table->unsignedBigInteger('first_word_id')->nullable();
            $table->unsignedBigInteger('last_word_id')->nullable();

            $table->unsignedInteger('verses_count')->default(0);

            $table->json('verse_mapping')->nullable();

            $table->timestamp('provider_updated_at')->nullable();

            $table->timestamps();

            $table->unique(
                ['mushaf_id', 'page_number']
            );
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('quran_mushaf_pages');
    }
};
