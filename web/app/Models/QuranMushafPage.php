<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class QuranMushafPage extends Model
{
    protected $fillable = [
        'mushaf_id',
        'page_number',
        'first_verse_id',
        'last_verse_id',
        'first_word_id',
        'last_word_id',
        'verses_count',
        'verse_mapping',
        'provider_updated_at',
    ];

    protected function casts(): array
    {
        return [
            'verse_mapping' => 'array',
            'provider_updated_at' => 'datetime',
        ];
    }

    public function mushaf(): BelongsTo
    {
        return $this->belongsTo(QuranMushaf::class, 'mushaf_id');
    }
}