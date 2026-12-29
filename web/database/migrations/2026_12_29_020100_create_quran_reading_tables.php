<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * changed_at adalah waktu perubahan di HP, dipakai untuk menentukan
     * perubahan mana yang terbaru saat beberapa perangkat disinkronkan.
     */
    public function up(): void
    {
        Schema::create('quran_bookmarks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('chapter_id');
            $table->unsignedSmallInteger('verse_number');
            // Baris yang dihapus tetap disimpan agar perubahan lama dari
            // perangkat lain tidak memunculkannya kembali.
            $table->boolean('is_deleted')->default(false);
            $table->dateTime('changed_at', 3);

            $table->unique(['user_id', 'chapter_id', 'verse_number']);
        });

        Schema::create('quran_last_reads', function (Blueprint $table) {
            $table->foreignId('user_id')->primary()->constrained()->cascadeOnDelete();
            $table->unsignedSmallInteger('chapter_id');
            $table->unsignedSmallInteger('verse_number');
            $table->unsignedSmallInteger('page_number')->nullable();
            $table->dateTime('changed_at', 3);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('quran_last_reads');
        Schema::dropIfExists('quran_bookmarks');
    }
};
