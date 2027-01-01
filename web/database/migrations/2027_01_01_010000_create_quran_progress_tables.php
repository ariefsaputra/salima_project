<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('quran_progress_marks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            // khatam:   group = khatam ke berapa, item = halaman mushaf
            // tahfidz:  group = surah, item = ayat yang dihafal
            // murajaah: group = surah, item = 0
            $table->string('kind', 10);
            $table->unsignedSmallInteger('group_number');
            $table->unsignedSmallInteger('item_number');
            // Tanda yang dibatalkan tetap disimpan agar perubahan lama dari
            // perangkat lain tidak memunculkannya kembali.
            $table->boolean('is_marked');
            // Tanggal di HP, untuk hitungan per hari.
            $table->date('marked_on');
            $table->dateTime('changed_at', 3);

            $table->unique(['user_id', 'kind', 'group_number', 'item_number'], 'quran_progress_marks_unique');
        });

        Schema::create('quran_progress_targets', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('kind', 10);
            $table->json('settings');
            $table->dateTime('changed_at', 3);

            $table->unique(['user_id', 'kind']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('quran_progress_targets');
        Schema::dropIfExists('quran_progress_marks');
    }
};
