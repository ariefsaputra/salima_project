<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class QuranBookmark extends Model
{
    public $timestamps = false;

    protected $dateFormat = 'Y-m-d H:i:s.v';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'chapter_id' => 'integer',
            'verse_number' => 'integer',
            'is_deleted' => 'boolean',
            'changed_at' => 'immutable_datetime',
        ];
    }

    public function verseKey(): string
    {
        return "{$this->chapter_id}:{$this->verse_number}";
    }
}
