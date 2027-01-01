<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class QuranProgressMark extends Model
{
    public $timestamps = false;

    protected $dateFormat = 'Y-m-d H:i:s.v';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'group_number' => 'integer',
            'item_number' => 'integer',
            'is_marked' => 'boolean',
            'changed_at' => 'immutable_datetime',
        ];
    }

    /** Tanggal di HP, misalnya `2027-01-01`. */
    public function markedOn(): string
    {
        return substr($this->marked_on, 0, 10);
    }
}
