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
        Schema::create('quran_sync_states', function (Blueprint $table) {
            $table->id();

            $table->string('provider');
            $table->string('resource_key');

            $table->longText('sync_token')->nullable();
            $table->unsignedBigInteger('sync_sequence')->default(0);

            $table->unsignedInteger('schema_version')->nullable();

            $table->timestamp('last_synced_at')->nullable();

            $table->timestamps();

            $table->unique(['provider', 'resource_key']);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('quran_sync_states');
    }
};
