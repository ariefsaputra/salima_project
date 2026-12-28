<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class QuranSyncState extends Model
{
    protected $fillable = [
        'provider',
        'resource_key',
        'sync_token',
        'sync_sequence',
        'schema_version',
        'last_synced_at',
    ];

    protected function casts(): array
    {
        return [
            'sync_sequence' => 'integer',
            'schema_version' => 'integer',
            'last_synced_at' => 'datetime',
        ];
    }
}