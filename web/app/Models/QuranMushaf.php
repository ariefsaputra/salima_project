<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class QuranMushaf extends Model
{
    protected $fillable = [
        'provider_mushaf_id',
        'name',
        'description',
        'pages_count',
        'lines_per_page',
        'default_font_name',
        'mapping_mode',
        'qirat_id',
        'qirat_name',
    ];

    public function pages(): HasMany
    {
        return $this->hasMany(QuranMushafPage::class, 'mushaf_id');
    }
}