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
        Schema::create('quran_mushafs', function (Blueprint $table) {
            $table->id();

            $table->unsignedBigInteger('provider_mushaf_id')->unique();
            $table->string('name');
            $table->text('description')->nullable();

            $table->unsignedInteger('pages_count');
            $table->unsignedInteger('lines_per_page')->nullable();

            $table->string('default_font_name')->nullable();
            $table->string('mapping_mode')->nullable();

            $table->unsignedBigInteger('qirat_id')->nullable();
            $table->string('qirat_name')->nullable();

            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('quran_mushafs');
    }
};
