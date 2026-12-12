<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class ParentProfile extends Model
{
    use HasUlids;

    protected $fillable = ['display_name', 'timezone', 'sync_version'];

    protected function casts(): array
    {
        return [
            'sync_version' => 'integer',
            'sync_version_changed_at' => 'datetime',
        ];
    }

    public function followers(): BelongsToMany
    {
        return $this->belongsToMany(Follower::class)->withTimestamps();
    }

    public function devices(): HasMany
    {
        return $this->hasMany(Device::class);
    }

    public function medicines(): HasMany
    {
        return $this->hasMany(Medicine::class)->orderBy('created_at')->orderBy('id');
    }
}
