<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class QuranLastRead extends Model
{
    public $timestamps = false;

    public $incrementing = false;

    protected $primaryKey = 'user_id';

    protected $dateFormat = 'Y-m-d H:i:s.v';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'chapter_id' => 'integer',
            'verse_number' => 'integer',
            'page_number' => 'integer',
            'changed_at' => 'immutable_datetime',
        ];
    }

    public function verseKey(): string
    {
        return "{$this->chapter_id}:{$this->verse_number}";
    }
}
