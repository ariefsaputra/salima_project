<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class QuranProgressTarget extends Model
{
    public $timestamps = false;

    protected $dateFormat = 'Y-m-d H:i:s.v';

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'settings' => 'array',
            'changed_at' => 'immutable_datetime',
        ];
    }
}
